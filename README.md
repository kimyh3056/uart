# UART Core IP (Verilog-2001)

센서 및 외부 주변장치와의 직렬 통신에 바로 재사용할 수 있도록 설계한 **범용 UART 핵심 IP 코어**입니다.  
**Digilent Zybo Z7-10 (125 MHz)** 환경을 기본 파라미터로 작성되었으며, `CLK_FREQ`와 `BAUD_RATE` 파라미터만 변경하여 다양한 보드·센서에 그대로 적용할 수 있습니다.

---

## 주요 스펙 (Specifications)

| 항목 | 사양 |
| :--- | :--- |
| **HDL** | Verilog-2001 |
| **프레임 포맷** | 8N1 (1 Start bit, 8 Data bits LSB-first, No Parity, 1 Stop bit) |
| **기본 클럭 / 보드레이트** | 125 MHz / 115,200 bps (파라미터화, 오차율 -0.27%) |
| **오버샘플링** | 16x Oversampling (비트 중앙 샘플링) |
| **동작 모드** | Full-Duplex (TX / RX 독립 동시 송수신) |
| **안정성 기능** | RX 2-FF 입력 동기화(메타스태빌리티 방지), False Start 글리치 필터링, Framing Error 검출 |
| **검증 환경** | Vivado Simulator (`xsim` 2022.1) |

---

## 디렉터리 및 모듈 구조

```text
uart/
├── rtl/
│   ├── uart_core.v        # 통합 UART 핵심 IP Top 모듈 (외부 재사용 진입점)
│   ├── uart_baud_gen.v    # 16x 오버샘플링 틱 생성기
│   ├── uart_tx.v          # UART 송신기 FSM (글리치 없는 레지스터 출력)
│   └── uart_rx.v          # UART 수신기 FSM (2-FF sync + 16x 중앙 샘플링)
├── sim/
│   └── tb_uart.v          # 통합 검증 Testbench (5개 시나리오)
├── add_to_project.tcl     # Vivado GUI 프로젝트 소스 일괄 등록 스크립트
├── build.tcl              # Vivado Batch 합성 확인 스크립트
└── .gitignore             # Vivado 빌드/캐시 임시 파일 제외
```

### 아키텍처 개요

```text
                       ┌──────────────────────┐
                       │    uart_baud_gen     │
                       │  (16x Oversampling)  │
                       └──────────┬───────────┘
                                  │ w_tick_16x
                 ┌────────────────┴────────────────┐
                 ▼                                 ▼
        ┌────────────────┐                ┌────────────────┐
        │    uart_tx     │                │    uart_rx     │
        │  (8N1 TX FSM)  │                │ (2-FF + RX FSM)│
        └────────┬───────┘                └────────▲───────┘
                 │ o_tx_serial                     │ i_rx_serial
                 ▼                                 │
              [TX Pin]                          [RX Pin]
```

---

## 포트 인터페이스 (`uart_core`)

| 포트명 | 방향 | 폭 | 설명 |
| :--- | :---: | :---: | :--- |
| `i_clk` | Input | 1 | 시스템 클럭 (기본 125 MHz) |
| `i_rst_n` | Input | 1 | 비동기 Active-Low 리셋 |
| `i_tx_start` | Input | 1 | 송신 시작 트리거 (1-clock 펄스, `o_tx_busy == 0`일 때 인가) |
| `i_tx_data` | Input | 8 | 송신할 8비트 데이터 |
| `o_tx_busy` | Output | 1 | 송신 진행 중 플래그 (`1`: Busy, `0`: Idle) |
| `o_tx_done` | Output | 1 | 송신 완료 1-clock 펄스 |
| `o_rx_data` | Output | 8 | 수신 완료된 8비트 데이터 |
| `o_rx_done` | Output | 1 | 정상 수신 완료 1-clock 펄스 |
| `o_rx_err` | Output | 1 | Framing Error (Stop bit ≠ 1) 검출 1-clock 펄스 |
| `i_rx_serial` | Input | 1 | 외부 시리얼 수신 핀 (센서 TX 연결) |
| `o_tx_serial` | Output | 1 | 외부 시리얼 송신 핀 (센서 RX 연결) |

---

## 다른 프로젝트(센서 통신 등)에서의 사용 예시

`rtl/` 폴더의 4개 파일을 프로젝트에 포함하고 `uart_core`를 인스턴스화합니다.

```verilog
uart_core #(
    .CLK_FREQ  (125_000_000),
    .BAUD_RATE (9_600)          // 예: GPS, 블루투스, 미세먼지 센서 등
) u_sensor_uart (
    .i_clk       (sysclk),
    .i_rst_n     (rst_n),
    .i_tx_start  (cmd_send),
    .i_tx_data   (cmd_byte),
    .o_tx_busy   (tx_busy),
    .o_tx_done   (tx_done),
    .o_rx_data   (sensor_byte),
    .o_rx_done   (sensor_valid),
    .o_rx_err    (rx_err),
    .i_rx_serial (pmod_rx),
    .o_tx_serial (pmod_tx)
);
```

---

## 시뮬레이션 검증 결과 (`tb_uart.v`)

Vivado `xsim` 2022.1 환경에서 아래 5개 시나리오를 검증하여 **0 errors**로 통과했습니다.

1. **TX → RX Loopback (Corner Cases)**: `0x55`, `0xAA`, `0x00`, `0xFF`, `0x3C`, `0xA5` 패턴 송수신 일치
2. **Full-Duplex 동시 송수신**: TX(`0xC3`) 송신과 RX(`0x7E`) 수신 동시 수행 검증
3. **Back-to-Back 연속 센서 패킷 수신**: 4바이트 연속 프레임(`0xAA 0x55 0x12 0x34`) 유실 없이 수신
4. **False Start 글리치 필터링**: 1/8-bit 폭의 짧은 Low 노이즈 무시 확인
5. **Framing Error 검출**: Stop bit = `0` 주입 시 `o_rx_err` 정상 발생 확인

### Vivado GUI에서 프로젝트에 등록하기
Vivado Tcl Console에서 아래 명령을 실행하면 RTL과 Testbench가 자동 등록됩니다.
```tcl
source C:/dev/uart/add_to_project.tcl
```
