# Review findings

## RTL issues inferred from supplied source

- HS RX. usb2_cdr_top sets en_eff low for HS and phy_top provides no HS receive bypass. A required HS RX packet cannot traverse that receive path as connected. This is a source review finding, not a simulation result.

## Testbench issues requiring simulation or design clarification

- The supplied testbench still has incomplete plan checks. See CURRENT_TESTPLAN_TRACE.md for each row. Written stimulus does not establish that every planned check is implemented.
- A new time-based peer path generates sub-clock HS phase, frequency offset, and edge variation. Its scheduling, reset interactions and exact compliance envelope have not been compiled or simulated.
- The random fault test assumes a held J/K after a chosen byte produces the selected stuffing error at LS/FS or an HS EOP indication. Boundary behavior, including the last emitted byte and recovery, needs a dedicated packet-aware oracle and simulation.
- The error tests use architecture-specific packet abort, alignment, and status behavior. The complete top-level contract for truncated packets and timing bounds is required to distinguish a design violation from an allowed implementation.
- The RX reset boundary test uses a fixed architecture threshold. USB 2.0 section 7.1.7.5 permits a device to treat an LS/FS SE0 longer than 2.5 microseconds as reset. It does not by itself specify the exact assertion cycle used by this checker.
- The phase sweep changes the clock-enable phase for the DUT while keeping the underlying SIE divider clock unchanged. This is useful for clock-enable stress but is not evidence that an independently phased, real external SIE clock was integrated.
- The sweep Makefile uses Xcelium -defparam options. Xcelium syntax and the UVM connections remain unverified.
- The original project documentation contains earlier status and run counts. Use CURRENT_IMPLEMENTATION_README.md and CURRENT_TESTPLAN_TRACE.md for this update.

## Blocked plan features

PHY-22 through PHY-25 require digital controls, status, system roles, or analog behavior not exposed by the supplied top-level interface. Implementing their system-level checks requires the corresponding integration interface and architecture contract.

No compile, test, or coverage result has been obtained in the current environment.
