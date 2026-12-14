RTL = rtl/level_crossing_controller.v
TB  = tb/tb_level_crossing_controller.v

sim:
	iverilog -g2005 -o sim.out $(RTL) $(TB)
	vvp sim.out | tee sim/simulation_log.txt

wave: sim
	python3 sim/plot_waveform.py

synth:
	yosys -q -l synthesis/reports/yosys_synthesis.log -p "read_verilog $(RTL); hierarchy -top level_crossing_controller; proc; fsm; opt; memory; techmap; opt; abc -g AND,NAND,OR,NOR,XOR,XNOR,MUX; opt_clean; stat; write_verilog -noattr synthesis/level_crossing_netlist.v; show -format png -prefix synthesis/schematics/gate_level_schematic -colors 2 -width -stretch"

clean:
	rm -f sim.out sim/waves.vcd

.PHONY: sim wave synth clean
