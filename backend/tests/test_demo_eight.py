from app.demo_eight import FILENAMES, write_matching_report


def matching_result(first, second, run):
    return {
        "teams": [
            {"team_id": f"test-{run}-a", "files": first, "reason": "90점"},
            {"team_id": f"test-{run}-b", "files": second, "reason": "85점"},
        ],
    }


def test_report_keeps_history_and_compares_inputs_and_team_members(tmp_path):
    report = tmp_path / "matching_results.md"
    inputs = [f"비공개 테스트 원문 {index}" for index in range(8)]
    write_matching_report(report, inputs, matching_result(FILENAMES[:4], FILENAMES[4:], 1))

    inputs[1] = "두 번째 파일의 새 경험"
    first = [FILENAMES[index] for index in (0, 2, 3, 4)]
    second = [FILENAMES[index] for index in (1, 5, 6, 7)]
    write_matching_report(report, inputs, matching_result(first, second, 2))
    write_matching_report(report, inputs, matching_result(second[::-1], first[::-1], 3))

    content = report.read_text(encoding="utf-8")
    assert content.count("# 8인 매칭 결과") == 1
    assert "01.txt, 02.txt, 03.txt, 04.txt" in content
    assert "02.txt, 06.txt, 07.txt, 08.txt" in content
    assert "직전 실행 대비 바뀐 입력 파일 02.txt" in content
    assert "팀 조합 변경" in content
    assert "직전 실행 대비 바뀐 입력 파일 없음" in content
    assert "팀 조합 동일" in content
    assert all(f"test-{run}-a" in content for run in range(1, 4))
    assert "비공개 테스트 원문" not in content and inputs[1] not in content
