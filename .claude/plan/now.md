---
format: 1
title: 지금 계획
description: 책상의 지금 계획 19단계(끝 18), 하는 중 S16 [이후] Studio 실환경 스위트
status: active
---

# 지금 계획

- [x] S1 인계 문서 검증
  주장 9건 실측. 1건(luau-lsp 1.70.1)은 미측정
- [x] S2 사실 정정 문서 반영
  stylua 경고, fflag 확인 무효 표시, init.luau 원인, Merge 원인 (재현 완료분만)
- [x] S3 (A & B)? 실측
  MergeInner 를 빼고 analyze 해서 깨지는 꼴이 있는지 찾고, 없으면 문구를 좁힌다
- [x] S4 delegate 일원화 (Q1)
  로컬 delegate-agy 스킬·스크립트 → qwreey-delegate 플러그인, AGENTS.md 추가
- [x] S5 luau-lsp 진단 정합 (Q2)
  1.70.1 핀, 플래그 제거, 정의 파일 갱신. 플러그인 Roblox 모드는 다음 세션에서 진단으로 확인 필요
- [x] S6 luau-kb 팩 켜기 (Q3)
- [x] S7 .gitignore·메모리·세션 기록 (Q4~Q6)
- [x] S8 인계 파일 삭제
- [x] S9 개명: isNilable, namePattern, minBytes/maxBytes (Q13, Q15)
  기계적 치환, 각각 커밋
- [x] S10 id 를 예약 필드로 문서화 (Q14)
- [x] S11 구조화 에러 경로 구현 (Q7, Q12, Q16)
  v2 지연 실패로 구현, 4380bb1
- [x] S12 Type.Tuple 개명 (Q11)
  결정 대기
- [x] S13 [이후] agy 5차 리뷰
  agy 5차(LAZY-01) 재현해 고침, 기록 .claude/audit/agy/2026-11-23-lazy-failure-5.md
- [x] S14 [이후] 크기 사전 검사 진입점 (결정 9)
  Remote.measure (tbox_remote/src/limits.luau), cd6f577
- [x] S15 [이후] tbox_remote 구현
  코어(spec, pipeline, types)와 얇은 바인딩 구현, 검토 통과, cd6f577. 바인딩은 Studio 미실행 (S16 에서)
- [~] S16 [이후] Studio 실환경 스위트
  tbox-test 플레이스(임시, 영속성 없음)에서 tbox Studio 스위트와 tbox_remote 바인딩 실측. 다른 플레이스는 건드리지 않음
- [x] S17 [이후] TODO.md 정리 + B3-03·C2-05·NEW-09
  34463d2. EnumItem 옵션 타입 조임(B3-03), test-todo.md 삭제(C2-05), Merge 제한 문서화(NEW-09, Q29), TODO.md 는 열린 항목 6개만
- [x] S18 [기록만] OPT-02 정적 검사
  new solver 가 남는 키를 안 봐서 불가
- [x] S19 주석 정리 (스캐너 + Ref: 꼬리 + --- 문서 주석)
  a8617aa 기호 16건, cd109fa Ref 꼬리 107줄 + 이력 27줄, 문서 주석 커밋: 공개 API 약 90개 함수에 영어 ---. 한계: 다른 모듈에서 교집합으로 만든 Schema<T> 의 메서드 호버에는 문서가 안 뜸(luau-lsp)
