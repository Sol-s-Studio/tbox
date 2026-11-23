---
format: 1
title: String `minChars`/`maxChars` 가 잘못된 UTF-8 문자열을 만나면 어떻게 할까?
description: String `minChars`/`maxChars` 가 잘못된 UTF-8 문자열을 만나면 어떻게 할까? 답 fail) 제약 실패로 처리
status: archived; answered fail) 제약 실패로 처리
id: Q31
urgency: soon
blocks: 없음 (바꾸면 검사 한 줄과 테스트만 수정)
recommended: fail
created: 2026-11-23T06:53:28.139Z
answered: 2026-11-23T06:54:46.828Z
answer: fail
---

# Q31. String `minChars`/`maxChars` 가 잘못된 UTF-8 문자열을 만나면 어떻게 할까?

## 맥락

글자 수는 `utf8.len` (코드포인트 수)으로 세는데, 잘못된 UTF-8 이면 nil 이 나와 셀 수 없습니다. `validUtf8Only` 를 안 켠 스키마에서의 처리를 정해야 합니다.

- 조합형 자모, ZWJ 이모지는 보이는 한 글자가 여러 코드포인트라 "글자 수" 는 코드포인트 수입니다 (문서에 적음).
- `pattern` 옵션은 Instance 의 `namePattern` 과 같은 규칙(앵커 없는 Lua 패턴, 팩토리에서 빈 문자열로 검증, 검사 중 에러는 pcall 로 제약 실패)으로 함께 넣습니다. 메시지에는 값이 아니라 패턴만 넣습니다 (긴 사용자 입력을 메시지에 싣지 않음).

## 선택지

- fail) 제약 실패로 처리
  글자 수를 세려면 UTF-8 이어야 하므로 validUtf8Only 와 같은 메시지(invalid UTF-8 string)로 거부. 옵션 하나로 끝
- require) validUtf8Only 를 강제
  minChars/maxChars 를 주면서 validUtf8Only 를 안 켜면 팩토리 에러. 명시적이지만 옵션 두 개를 항상 같이 써야 함
- bytes) 바이트 수로 대체
  잘못된 문자열도 통과시키지만 의미가 달라져 권하지 않음

**권장 fail) 제약 실패로 처리**
권장안으로 진행합니다. 글자 수 제한은 사용자 텍스트에 쓰이고, 그 텍스트는 어차피 UTF-8 이어야 하므로 거부가 자연스럽습니다

## 코멘트

- 2026-11-23T06:54:41.592Z user: 그런데 minChars 는 그걸 내포하지 않는것 같은데. 특히 Char 가 utf8인코딩인지 알 수가 없는거니까
- 2026-11-23T06:55:37.716Z agent: 맞습니다. "Chars" 는 인코딩도, 글자 단위(코드포인트 / 보이는 글자)도 말해 주지 않습니다. Luau 가 아는 인코딩은 UTF-8 뿐이라(utf8 라이브러리) 세는 것은 "UTF-8 로 읽은 코드포인트 수"이고, 이름을 그대로 `minCodepoints`/`maxCodepoints` 로 바꾸겠습니다. 잘못된 UTF-8 은 코드포인트를 셀 수 없으니 거부하는 것도 이름과 맞습니다. 다른 이름(`minUtf8Chars` 등)을 원하시면 알려 주세요. 이 이름으로 진행합니다.
- 2026-11-23T06:55:39.331Z agent: 잘못된 UTF-8 은 제약 실패(invalid UTF-8 string). 옵션 이름은 인코딩과 단위를 드러내는 `minCodepoints`/`maxCodepoints` (utf8.len 의 코드포인트 수, 보이는 글자 수가 아님).
- 2026-11-23T07:01:03.517Z agent: 잘못된 UTF-8 은 제약 실패(invalid UTF-8 string). 옵션 이름은 `minUtf8Chars`/`maxUtf8Chars` (utf8.len 이 세는 UTF-8 characters 수). `Chars` 만으로는 인코딩을 모르고, `Codepoints` 는 허용 범위처럼 읽혀 피함.

## 답

fail
