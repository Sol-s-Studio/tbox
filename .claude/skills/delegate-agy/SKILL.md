---
name: delegate-agy
description: tbox 에서 다른 모델 계열(Gemini 3.8 Flash, Antigravity CLI `agy`)에게 코드 리뷰·근본 원인 찾기·발견 묶기를 맡길 때 쓴다. 격리 worktree 에서 별도 uid 로 돌리고, 보고서의 모든 주장은 메인 세션이 직접 검증한다.
---

# delegate-agy — Gemini 에게 다른 시각을 맡기기

quad 의 같은 skill(`/code/Projects/quad/.claude/skills/delegate-agy/SKILL.md`)을 tbox 에 옮긴 것이다.

## 왜 쓰나

sonnet·opus 리뷰어는 같은 계열이라 보는 각도와 어휘가 겹친다. Gemini 는 맥락 민감도가 높고 틀 밖으로 튀어
근본 원인을 짚는 경우가 많다고 사용자가 평가했다(quad 에서 다패스 검증이 못 찾던 문제를 찾음). 대신 추론이 틀리거나
지어낸 말이 섞일 수 있고 조작 실수가 훨씬 잦다. **그래서 판정과 수정은 항상 메인 세션이 한다.**

- 모델은 `gemini-3.8-flash-high` 만 쓴다 (사용자: flash 가 pro 보다 빠르고 낫다, agy 토큰 한도는 넉넉함).
- 쓰지 말 것: 결정을 맡기기, 메인 레포에 직접 반영하기, 결정 이력이 필요한 판정을 맥락 없이 맡기기
  (필요한 이력은 프롬프트에 넣는다 — agy 는 이 레포의 CLAUDE.md 를 자동으로 싣지 않는다).

## 실행

1. 과제 프롬프트를 스크래치 디렉터리에 쓴다. 읽을 파일(CLAUDE.md, 리뷰 문서 등)을 경로로 주고, 반증 가능한 근거
   (파일:줄, 실행 출력)를 요구한다. 스크립트가 작업 환경 규칙(worktree 밖 쓰기 금지, git 금지, ulimit, 실행 방법,
   `AGY_REPORT.md` 에 한국어로 실측/추정 표시)을 앞에 붙인다.
2. 백그라운드로 돌린다 (이름만 다르면 동시에 여러 개 가능):

   ```
   .claude/tools/agy-delegate.sh run <이름> <프롬프트 파일> [--timeout 3600]
   ```

3. 끝나면 `/code/Projects/tbox-agy/<이름>/AGY_REPORT.md`, `.agy/guard.txt`(exit code, 메인 레포 변경 여부,
   worktree 변경 목록)를 읽는다. worktree 에서 파일을 고쳤다면 `git -c safe.directory=<wt> -C <wt> diff` 로 본다.
4. **모든 주장을 직접 확인한다.** 사용자에게 보고할 때는 Gemini 의 발견과 메인의 검증 결과를 구분해 적는다.
5. 다 읽었으면 `.claude/tools/agy-delegate.sh remove <이름>` 로 지운다. `list` 로 남은 것을 본다.
