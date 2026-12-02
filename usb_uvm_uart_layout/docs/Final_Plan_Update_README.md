# Final plan update

The supplied plan is mapped in `USB_PHY_Final_Plan_Traceability.md`. These changes add common-speed valid RX expectations, randomized packet speed at idle, and a TX long-byte-stream stress test. They do not yet implement every row of the plan.

The existing CDR does not recover HS. The peer still generates HS packets and publishes expected bytes; the scoreboard retains those expectations and reports missing RX. This is a design/integration failure rather than a successful unsupported-speed test. Actual results require simulation.

From `sim/` using Cadence Xcelium with UVM:

```
make compile
make run TEST=usb_phy_rx_directed_test USB_SPEED=0 SEED=1
make run TEST=usb_phy_rx_directed_test USB_SPEED=1 SEED=1
make run TEST=usb_phy_rx_directed_test USB_SPEED=2 SEED=1
make run TEST=usb_phy_random_path_test USB_SPEED=1 RANDOM_PACKETS=30 SEED=1
make run TEST=usb_phy_tx_max_length_test USB_SPEED=2 SEED=1
make regression SEED=1
```

`RANDOM_PACKETS` sets the total packet count, not a per-speed count. The pseudo-random selection does not guarantee each speed or transition is hit. `USB_SPEED` sets initial speed in the random test; subsequent speeds are randomized. Simulation and coverage must verify closure.

Missing work includes plan-wide error injection and recovery checks at HS, HS sub-clock source jitter/rate stimulus, detailed TX rate/gap/latency/negative-contract sweeps, and full coverage crosses. Some legacy tests still explicitly reject HS. HS chirp, suspend/resume and port control need additional RTL interfaces. See the traceability matrix before using the regression for signoff.

No simulator was available for compile, elaboration, or test execution. The new and changed UVM code is uncompiled and may need simulator fixes. Do not mark any row passed on the basis of this update.
