# typedefs

정적 분석(`mise run analyze`)이 쓰는 타입 정의 파일입니다. 저장소 코드가 아니라 외부에서 가져온 고정 사본입니다.

| 파일 | 출처 | 버전 |
| --- | --- | --- |
| `roblox/globalTypes.None.d.luau` | [luau-lsp](https://github.com/JohnnyMorganz/luau-lsp) `scripts/globalTypes.None.d.luau` (MIT) | luau-lsp `1.69.0` 태그 |

- 보안 수준 `None` 판을 씁니다. 라이브러리 코드는 플러그인 권한으로 실행되지 않으므로, 플러그인 전용 API 가
  빠진 정의가 실제 실행 환경과 맞습니다.
- `luau-lsp` 의 버전은 루트 `mise.toml` 에 고정돼 있습니다. 올릴 때는 두 버전을 함께 맞추세요:

  ```bash
  curl -sSfL -o typedefs/roblox/globalTypes.None.d.luau \
    https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/<버전>/scripts/globalTypes.None.d.luau
  ```

- 이 정의가 없으면 analyzer 가 `Vector3` 같은 타입을 몰라 src 의 Roblox 모듈에서 에러가 나고, 그 여파로 `Type`
  전체가 `any` 처럼 무너져 정적 테스트가 아무것도 검사하지 못하게 됩니다.
