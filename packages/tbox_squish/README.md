# tbox_squish

`tbox` 스키마로 기술된 값을 `buffer` 로 압축 직렬화/역직렬화하기 위한 라이브러리입니다. 특정
직렬화 라이브러리에 종속되지 않고, 호출측이 [Squash](https://github.com/Data-Oriented-House/Squash)
등 원하는 buffer-cursor 라이브러리의 push/pop 함수를 주입해서 쓰는 방식을 목표로 합니다 — 왜
squash 를 직접 의존성으로 두지 않는지는 `CLAUDE.md` 를 보세요.

`compile(schema, codecs)` 가 tbox 스키마를 순회하며 `Codec<Cursor, Value>` 를 만들어줍니다.
`Number`/`String`/`Boolean`/`Singleton`/`Optional`/`Array`(가변·고정 길이)/`Object`/`Merge`/`Union`/`Map`
을 지원합니다. `Any`/`Nil`/`Unsafe`/`Vector`/Roblox 데이터타입은 아직 지원하지 않고 compile 시점에
에러를 냅니다 (TODO). `Optional`/`Array`/`Object`/`Map` 은 `codecs` 에 주입된 `record`/`array`/`map`/
`optional` 합성 빌더에 그대로 위임하고(스키마 트리 전체가 한 번의 ser/des 로 묶입니다), `Union` 만
분기 태그+payload 를 직접 다룹니다 - 자세한 이유와 코덱 조합 규약은 `src/init.luau` 와 `CLAUDE.md`
에 설명되어 있습니다.

## 사용 계약

- **검증은 호출자 책임입니다.** `compile()` 이 만든 codec 은 값을 검증하지 않습니다 — `fixedLength`, `min`/`max`,
  길이 제한 등 어떤 제약도 강제하지 않으며, 위반 값을 push 하면 주입한 라이브러리 내부에서 엉뚱한 에러가 나거나
  값이 손상될 수 있습니다. **push 하기 전**과, 신뢰할 수 없는 곳(네트워크 등)에서 받은 버퍼라면 **pop 한 뒤에도**
  `Tbox:runtimeTypeCheck` 와 `Tbox:runtimeConstraintCheck` 를 모두 돌리세요. (`TNumber.encoding` 은 tbox 의 제약
  검사가 폭을 강제하므로, 검증을 거치면 고정폭 인코딩에서 잘리지 않습니다.)
- **스키마가 곧 와이어 포맷입니다.** 보내는 쪽과 받는 쪽이 같은 스키마로 `compile()` 해야 합니다. 특히:
  - `Union` 의 분기 태그는 `Type.Tuple(...)` 안의 **1부터 세는 분기 번호**입니다. 분기의 순서를 바꾸거나 중간에
    끼워 넣으면 호환성이 깨집니다. 분기는 tbox 와 같은 규칙(타입 검사가 통과하는 첫 분기)으로 고릅니다.
  - `record` 빌더에는 필드가 순서 없는 맵으로 넘어가므로, 주입하는 구현이 필드를 결정적인 순서로 배치해야
    합니다 (`Squish.record` 는 이름순).
- 같은 cursor 에 최상위 값을 여러 개 push 하면 squish 에서는 **역순으로** pop 됩니다 (squish 의 Cursor 규약).
  값 하나씩 별도 cursor 를 쓰거나, 여러 값을 하나의 `Object` 스키마로 묶으세요.

`pesde.toml` 이 `qwreey/tbox` 를 워크스페이스 의존성으로 참조하도록 설정되어 있습니다.
