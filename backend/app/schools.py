import csv
from functools import lru_cache
from pathlib import Path

UNIV_CATALOG = Path(__file__).resolve().parents[1] / "dataSet" / "univs.csv"

LEGACY_SCHOOL_REGIONS: dict[str, str] = {
    "hanbit": "seoul",
    "saebom": "seoul",
    "badagil": "busan",
}

SIDO_REGION_MAP: dict[str, str] = {
    "서울특별시": "seoul",
    "부산광역시": "busan",
    "대구광역시": "daegu",
    "인천광역시": "incheon",
    "광주광역시": "gwangju",
    "대전광역시": "daejeon",
    "울산광역시": "ulsan",
    "세종특별자치시": "sejong",
    "경기도": "gyeonggi",
    "강원특별자치도": "gangwon",
    "충청북도": "chungbuk",
    "충청남도": "chungnam",
    "전북특별자치도": "jeonbuk",
    "전라남도": "jeonnam",
    "경상북도": "gyeongbuk",
    "경상남도": "gyeongnam",
    "제주특별자치도": "jeju",
}


@lru_cache(maxsize=1)
def _load_catalog() -> tuple[dict[str, str], dict[str, frozenset[str]]]:
    regions: dict[str, str] = dict(LEGACY_SCHOOL_REGIONS)
    departments_by_school: dict[str, set[str]] = {}
    if UNIV_CATALOG.exists():
        with UNIV_CATALOG.open(encoding="utf-8-sig", newline="") as handle:
            for row in csv.DictReader(handle):
                univ = (row.get("대학명") or "").strip()
                campus = (row.get("캠퍼스") or "").strip()
                sido = (row.get("시도") or "").strip()
                dept = (row.get("학과명") or "").strip()
                if not univ or not dept:
                    continue
                school_id = f"{univ}|{campus}|{sido}"
                regions[school_id] = SIDO_REGION_MAP.get(sido, sido)
                departments_by_school.setdefault(school_id, set()).add(dept)
    frozen_departments = {
        school_id: frozenset(depts)
        for school_id, depts in departments_by_school.items()
    }
    return regions, frozen_departments


def school_regions() -> dict[str, str]:
    return _load_catalog()[0]


def campus_departments() -> dict[str, frozenset[str]]:
    return _load_catalog()[1]


def is_known_school(school_id: str | None) -> bool:
    return school_id is not None and school_id in school_regions()


def is_valid_catalog_school_department(school_id: str, department: str) -> bool:
    departments = campus_departments().get(school_id)
    if not departments:
        return False
    return department.strip() in departments


def school_region(school_id: str | None) -> str | None:
    if school_id is None:
        return None
    return school_regions().get(school_id)
