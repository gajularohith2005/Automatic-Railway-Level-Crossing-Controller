`timescale 1ns/1ps
// Self-checking testbench for level_crossing_controller
module tb_level_crossing_controller;

    reg  clk = 0, rst_n = 0, sensor_in = 0, sensor_out = 0;
    wire gate_close, gate_open, buzzer, warning_lamp;
    wire road_red, road_yellow, road_green;

    level_crossing_controller #(.WARN_CYCLES(4), .CLOSE_CYCLES(4), .OPEN_CYCLES(4)) dut (
        .clk(clk), .rst_n(rst_n), .sensor_in(sensor_in), .sensor_out(sensor_out),
        .gate_close(gate_close), .gate_open(gate_open), .buzzer(buzzer),
        .warning_lamp(warning_lamp), .road_red(road_red),
        .road_yellow(road_yellow), .road_green(road_green));

    always #5 clk = ~clk;

    integer errors = 0, checks = 0;

    task check(input cond, input [511:0] msg);
        begin
            checks = checks + 1;
            if (!cond) begin
                errors = errors + 1;
                $display("[FAIL] t=%0t  %0s", $time, msg);
            end else
                $display("[PASS] t=%0t  %0s", $time, msg);
        end
    endtask

    task wait_clk(input integer n); begin repeat (n) @(posedge clk); #1; end endtask
    task pulse_in;  begin sensor_in  = 1; wait_clk(3); sensor_in  = 0; wait_clk(1); end endtask
    task pulse_out; begin sensor_out = 1; wait_clk(3); sensor_out = 0; wait_clk(1); end endtask
    task do_reset;  begin rst_n = 0; wait_clk(2); rst_n = 1; wait_clk(2); end endtask

    // ---- safety monitor, runs for the whole simulation ----
    always @(posedge clk) begin
        if (road_green && (gate_close || gate_open || buzzer))
            begin errors = errors + 1; $display("[FAIL] t=%0t  road green while crossing active", $time); end
        if (gate_close && gate_open)
            begin errors = errors + 1; $display("[FAIL] t=%0t  gate driven both ways", $time); end
        if ((road_red + road_yellow + road_green) != 1)
            begin errors = errors + 1; $display("[FAIL] t=%0t  road signal not one-hot", $time); end
    end

    initial begin
        $dumpfile("sim/waves.vcd");
        $dumpvars(0, tb_level_crossing_controller);

        // 1. Reset
        wait_clk(3); rst_n = 1; wait_clk(2);
        $display("--- Test 1: reset state");
        check(road_green && !buzzer && !gate_close && !gate_open, "idle after reset: green, no alarm");

        // 2. Normal crossing
        $display("--- Test 2: normal crossing");
        pulse_in;
        check(road_yellow && buzzer, "warning: road yellow + buzzer");
        wait_clk(5);
        check(gate_close && road_red, "gate closing with road red");
        wait_clk(4);
        check(!gate_close && !gate_open && road_red && buzzer, "train passing: gate closed, red, alarm on");
        wait_clk(10);
        check(road_red, "gate stays closed until exit sensor");
        pulse_out;
        check(gate_open && road_red, "gate opening, road still red");
        wait_clk(6);
        check(road_green && !buzzer && !gate_open, "back to idle: road green, alarm off");

        // 3. Two trains back to back
        $display("--- Test 3: back-to-back trains");
        pulse_in; wait_clk(12);
        pulse_in; wait_clk(3);
        pulse_out;
        check(road_red && !gate_open && buzzer, "gate stays closed after first train leaves");
        pulse_out;
        check(gate_open, "gate opens after second train leaves");
        wait_clk(6);
        check(road_green, "idle again");

        // 4. Exit sensor with no entry
        $display("--- Test 4: exit without entry");
        pulse_out;
        check(road_red && buzzer && warning_lamp && !gate_open, "FAULT: safe outputs");
        wait_clk(20);
        check(road_red && buzzer, "FAULT is latched");
        do_reset;
        check(road_green && !buzzer, "reset clears FAULT");

        // 5. Reset in the middle of a crossing
        $display("--- Test 5: reset mid-crossing");
        pulse_in; wait_clk(8);
        do_reset;
        check(road_green && !buzzer && !gate_close, "reset returns to idle");

        // 6. Both sensors fire together while idle
        $display("--- Test 6: simultaneous sensors in idle");
        sensor_in = 1; sensor_out = 1; wait_clk(4);
        sensor_in = 0; sensor_out = 0; wait_clk(2);
        check(road_red && buzzer, "FAULT on illegal sensor combination");
        do_reset;

        // 7. Exit before gate closed
        $display("--- Test 7: exit before gate closed");
        pulse_in; wait_clk(1);
        pulse_out;
        check(road_red && buzzer && warning_lamp && !gate_close, "FAULT: exit before gate closed");
        do_reset;

        // 8. New train while the gate is opening
        $display("--- Test 8: train arrives while gate opening");
        pulse_in; wait_clk(14);
        pulse_out;
        check(gate_open, "gate opening");
        pulse_in;
        check(gate_close && road_red, "gate reverses and closes again");
        wait_clk(6);
        pulse_out; wait_clk(8);
        check(road_green, "clean finish after reversal");

        $display("=================================================");
        $display(" Checks: %0d   Errors: %0d  -> %0s", checks, errors, (errors==0) ? "ALL TESTS PASSED" : "FAILED");
        $display("=================================================");
        $finish;
    end
endmodule
