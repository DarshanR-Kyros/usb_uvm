# USB 2.0 PHY UVM environment

This project retains the attached UART bench's folder structure. `phy_agent/` contains the USB SIE byte agent (the PHY has no APB port); `phy_bfm_agent/` contains the active USB line peer, `env/` contains top, scoreboard, wire oracle and coverage, `rtl/` contains supplied DUT plus interfaces, `test/` contains directed tests, `test_pkg/` contains the UVM package, and `sim/` contains Xcelium commands.

The peer drives received SYNC/NRZI/stuffed payload/EOP through the resolved D+/D- analog front-end pins and separately listens to DUT TX pins. The TX oracle constructs symbols from accepted SIE handshakes, compares line symbols and duration, decodes bytes independently, then the scoreboard compares bytes and packet tags. On RX, expected bytes are published by the peer before it drives SYNC; the scoreboard checks actual DataOut and SOP/EOP and status events. See `SLAVE_MODEL_README.md` and `TESTPLAN.md`.

Read `ANALYSIS.md` for the full port contract, UART files excluded, design mismatches, AFE assumptions and implemented scope. Run from `sim/` with Cadence Xcelium and a UVM 1.2 compatible library (`make compile`, `make regression`). No suitable simulator is installed here: all test results remain Pending. The peer emits and checks HS line traffic and HS turnaround, and the wire checker verifies DUT HS TX. HS receive decoding remains unsupported in the supplied CDR. The run scripts require this source tree layout.

The UVM top generates the shared SIE clock-enable with `usb_sie_clk_gen` (`DIV=8`): `phy_if.sie_clk_en` is driven from the 480 MHz system clock and is connected to the updated `phy_top`. Do not drive this signal from a UVM sequence or driver.

## Transaction logs

Default `UVM_MEDIUM` verbosity prints `USB_PEER_PACKET` / `USB_PEER_DATA` for intended device data, `USB_RX_EXPECT` for the queued receive oracle, `USB_TX_SIE` for bytes accepted by the PHY transmitter, and `USB_SLAVE_SENT` for bytes scheduled by the peer. `USB_TX_COMPARE` and `USB_RX_COMPARE` print every expected and actual byte with `MATCH` or `MISMATCH`, speed, SOP and EOP. `USB_RX_UNSCORED` labels fault stimulus for which no expected byte was supplied. `USB_RX_STATUS` prints observed flags and configured error expectations. `USB_TX_WIRE` reports packet-level timing and line-symbol match results; symbol mismatches also produce `UVM_ERROR` with the symbol index and expected/actual D+/D− levels. Logs are event-based, so there is no per-system-clock message flood. In `sim/`, use `make run TEST=usb_phy_full_path_test USB_SPEED=1 UVM_VERBOSITY=UVM_MEDIUM`; inspect `logs/*.log` and search for `USB_TX_COMPARE|USB_RX_COMPARE|MISMATCH|UVM_ERROR`. No simulator was available here, so these messages have not yet been observed in a run.

### Per-packet randomized TX speed and HS source rate

The `usb_phy_tx_random_test` selects LS, FS, and HS independently at packet boundaries. Payload bytes and inter-byte gaps are randomized with speed-aware constraints: LS/FS gaps are 0-20 system clocks; HS gaps are limited to 0-4 system clocks. The HS restriction prevents the SIE driver from feeding the 16-entry TX FIFO more slowly than the HS PISO consumes bytes, which would cause a packet underrun. Use `USB_TX_RX_LOOPBACK=1` to enable the configured internal TX-to-RX path.
