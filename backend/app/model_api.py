"""Call the configured model for each task using its server-side credentials."""
import json
import logging
import tomllib
from pathlib import Path

import httpx

from app import local_model
from app.config import ModelEndpoint, settings
from app.policy import ROLE_WEIGHTS

PROMPTS_FILE = Path(__file__).resolve().parents[1] / "config" / "model_prompts.toml"
MAX_RESPONSE_BYTES = 128 * 1024
logger = logging.getLogger(__name__)


class InvalidModelResponse(ValueError):
    pass


def load_prompts(section: str, *keys: str) -> dict[str, str]:
    try:
        prompts = tomllib.loads(PROMPTS_FILE.read_text(encoding="utf-8-sig"))[section]
        values = {key: prompts[key] for key in keys}
    except (OSError, ValueError, KeyError, TypeError):
        logger.error("Cannot load prompt settings from %s [%s]", PROMPTS_FILE, section)
        raise RuntimeError("model_prompt_config_error") from None
    for key, value in values.items():
        if not isinstance(value, str) or not value.strip():
            logger.error("Expected non-empty prompt text for [%s].%s in %s", section, key, PROMPTS_FILE)
            raise RuntimeError("model_prompt_config_error")
    return {key: value.strip() for key, value in values.items()}


def post_json(endpoint: ModelEndpoint, body: dict) -> dict:
    headers = {"Authorization": f"Bearer {endpoint.api_key}"} if endpoint.api_key else {}
    try:
        with httpx.stream("POST", endpoint.url, json=body, headers=headers, timeout=endpoint.timeout) as response:
            response.raise_for_status()
            data = bytearray()
            for chunk in response.iter_bytes():
                if len(data) + len(chunk) > MAX_RESPONSE_BYTES:
                    raise InvalidModelResponse("oversized_model_response")
                data.extend(chunk)
    except httpx.HTTPError:
        # Provider error bodies may echo prompts or credentials.
        raise RuntimeError("model_unavailable") from None

    try:
        output = json.loads(data)
    except (ValueError, RecursionError):
        raise InvalidModelResponse("invalid_model_response") from None
    if not isinstance(output, dict):
        raise InvalidModelResponse("invalid_model_response")
    return output


def infer(endpoint: ModelEndpoint, task: str, payload: dict) -> dict:
    if endpoint.protocol == "task_json":
        body = {"task": task, "input": payload}
        if endpoint.model:
            body["model"] = endpoint.model
        return post_json(endpoint, body)

    prompt = load_prompts("chat_completions", task)[task]
    response = post_json(endpoint, {
        "model": endpoint.model,
        "messages": [
            {"role": "system", "content": prompt},
            {"role": "user", "content": json.dumps(payload, ensure_ascii=False)},
        ],
    })
    try:
        choice = response["choices"][0]
        if choice.get("finish_reason") not in {None, "stop"}:
            raise ValueError("incomplete completion")
        content = choice["message"]["content"]
        if not isinstance(content, str):
            raise TypeError("content must be str")
        stripped = content.strip()
        if stripped.startswith("```"):
            lines = stripped.splitlines()
            if len(lines) >= 2 and lines[-1].strip() == "```":
                stripped = "\n".join(lines[1:-1]).strip()
        output = json.loads(stripped)
    except (LookupError, TypeError, ValueError, AttributeError, RecursionError):
        raise InvalidModelResponse("invalid_model_response") from None
    if not isinstance(output, dict):
        raise InvalidModelResponse("invalid_model_response")
    return output


def choose_with_predicates(endpoint: ModelEndpoint, payload: dict) -> dict:
    combinations = payload["combinations"]
    prompts = load_prompts("decisions_predicate", "context", *ROLE_WEIGHTS)
    context = prompts["context"]
    if "{party_ids}" not in context:
        logger.error("Expected {party_ids} in [decisions_predicate].context in %s", PROMPTS_FILE)
        raise RuntimeError("model_prompt_config_error")
    questions = [
        {
            "type": "predicate",
            "name": f"team_{index}_{criterion}",
            "instructions": context.replace("{party_ids}", ", ".join(party_ids)) + "\n" + prompts[criterion],
        }
        for index, party_ids in enumerate(combinations)
        for criterion in ROLE_WEIGHTS
    ]
    response = post_json(endpoint, {
        "model": endpoint.model,
        "input": json.dumps(payload, ensure_ascii=False, separators=(",", ":")),
        "questions": questions,
    })
    expected_names = {question["name"] for question in questions}
    probabilities = {}
    answers = response.get("answers")
    if not isinstance(answers, list) or len(answers) != len(expected_names):
        raise InvalidModelResponse("invalid_model_response")
    for answer in answers:
        if not isinstance(answer, dict) or answer.get("type") != "predicate":
            raise InvalidModelResponse("invalid_model_response")
        name, probability = answer.get("name"), answer.get("probability")
        if (
            not isinstance(name, str) or name not in expected_names or name in probabilities
            or type(probability) not in (int, float) or not 0 <= probability <= 1
        ):
            raise InvalidModelResponse("invalid_model_response")
        probabilities[name] = probability

    scores = [
        sum(weight * probabilities[f"team_{index}_{criterion}"] for criterion, weight in ROLE_WEIGHTS.items())
        for index in range(len(combinations))
    ]
    best = max(range(len(scores)), key=scores.__getitem__)
    details = ", ".join(
        f"{label} {probabilities[f'team_{best}_{key}']:.3f}"
        for key, label in (("role_fit", "역할 적합도"), ("reliability", "신뢰도"), ("related_experience", "관련 경험"))
    )
    return {
        "party_ids": combinations[best],
        "reason": f"{details} · 가중 합산 팀 점수 {scores[best] * 100:.1f}점",
    }


def normalize(clean_text: str) -> dict:
    if settings.portfolio_model is None:
        return local_model.normalize(clean_text)
    return infer(settings.portfolio_model, "normalize_portfolio", {"text": clean_text})


def analyze_bio(clean_text: str) -> dict:
    if settings.portfolio_model is None:
        return local_model.analyze_bio(clean_text)
    return infer(settings.portfolio_model, "analyze_bio", {"text": clean_text})


def choose_parties(payload: dict) -> dict:
    endpoint = settings.matching_model
    if endpoint is None:
        return local_model.choose_parties(payload)
    if endpoint.protocol == "decisions_predicate":
        return choose_with_predicates(endpoint, payload)
    return infer(endpoint, "choose_parties", payload)
