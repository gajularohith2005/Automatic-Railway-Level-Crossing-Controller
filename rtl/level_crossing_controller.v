// -----------------------------------------------------------------------------
// Automatic Railway Level Crossing Controller
//
// Moore FSM. Closes the gate before the train arrives and reopens it only after
// every train that entered the section has left. Any impossible sensor sequence
// drops the controller into a latched FAULT state (gate down, road red, alarm on)
// until reset.
//
// Sensors
//   sensor_in  : rising edge = a train has entered the approach section
//   sensor_out : rising edge = a train has left the crossing
// -----------------------------------------------------------------------------
module level_crossing_controller #(
    parameter WARN_CYCLES  = 8,   // warning time before the gate starts closing
    parameter CLOSE_CYCLES = 8,   // time the gate takes to close
    parameter OPEN_CYCLES  = 8    // time the gate takes to open
)(
    input  wire clk,
    input  wire rst_n,          // active-low, asynchronous assert
    input  wire sensor_in,
    input  wire sensor_out,

    output reg  gate_close,     // drive gate motor downward
    output reg  gate_open,      // drive gate motor upward
    output reg  buzzer,
    output reg  warning_lamp,
    output reg  road_red,
    output reg  road_yellow,
    output reg  road_green
);

    // ---------------- state encoding ----------------
    localparam [2:0] IDLE         = 3'd0,
                     WARNING      = 3'd1,
                     GATE_CLOSING = 3'd2,
                     TRAIN_PASS   = 3'd3,
                     GATE_OPENING = 3'd4,
                     FAULT        = 3'd5;

    reg [2:0] state;
    reg [7:0] timer;
    reg [1:0] trains;           // trains currently in the section (0..3)
    reg [2:0] blink;            // free-running counter for lamp flashing

    // ---------------- sensor synchronisers + edge detect ----------------
    reg [2:0] in_sync, out_sync;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            in_sync  <= 3'b000;
            out_sync <= 3'b000;
        end else begin
            in_sync  <= {in_sync[1:0],  sensor_in};
            out_sync <= {out_sync[1:0], sensor_out};
        end
    end
    wire in_evt  =  in_sync[1]  & ~in_sync[2];
    wire out_evt = out_sync[1]  & ~out_sync[2];

    always @(posedge clk or negedge rst_n)
        if (!rst_n) blink <= 3'd0;
        else        blink <= blink + 3'd1;

    // ---------------- next-state / datapath ----------------
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state  <= IDLE;
            timer  <= 8'd0;
            trains <= 2'd0;
        end else begin
            case (state)
                // ----------------------------------------------------------
                IDLE: begin
                    if (out_evt) begin                  // exit with no entry
                        state <= FAULT;
                    end else if (in_evt) begin
                        state  <= WARNING;
                        timer  <= WARN_CYCLES - 1;
                        trains <= 2'd1;
                    end
                end
                // ----------------------------------------------------------
                WARNING: begin
                    if (out_evt) state <= FAULT;        // exit before gate closed
                    else begin
                        if (in_evt && trains != 2'd3) trains <= trains + 2'd1;
                        if (timer == 0) begin
                            state <= GATE_CLOSING;
                            timer <= CLOSE_CYCLES - 1;
                        end else timer <= timer - 8'd1;
                    end
                end
                // ----------------------------------------------------------
                GATE_CLOSING: begin
                    if (out_evt) state <= FAULT;        // exit before gate closed
                    else begin
                        if (in_evt && trains != 2'd3) trains <= trains + 2'd1;
                        if (timer == 0) state <= TRAIN_PASS;
                        else            timer <= timer - 8'd1;
                    end
                end
                // ----------------------------------------------------------
                TRAIN_PASS: begin
                    if (in_evt && !out_evt) begin
                        if (trains != 2'd3) trains <= trains + 2'd1;
                    end else if (out_evt && !in_evt) begin
                        trains <= trains - 2'd1;
                        if (trains == 2'd1) begin       // last train has left
                            state <= GATE_OPENING;
                            timer <= OPEN_CYCLES - 1;
                        end
                    end
                end
                // ----------------------------------------------------------
                GATE_OPENING: begin
                    if (out_evt) state <= FAULT;
                    else if (in_evt) begin              // new train: close again
                        state  <= GATE_CLOSING;
                        timer  <= CLOSE_CYCLES - 1;
                        trains <= 2'd1;
                    end else if (timer == 0) state <= IDLE;
                    else timer <= timer - 8'd1;
                end
                // ----------------------------------------------------------
                FAULT: state <= FAULT;                  // latched until reset
                default: state <= FAULT;                // unreachable encodings
            endcase
        end
    end

    // ---------------- Moore outputs ----------------
    always @(*) begin
        gate_close   = 1'b0;
        gate_open    = 1'b0;
        buzzer       = 1'b0;
        warning_lamp = 1'b0;
        road_red     = 1'b1;     // default to the safe side
        road_yellow  = 1'b0;
        road_green   = 1'b0;
        case (state)
            IDLE: begin
                road_red   = 1'b0;
                road_green = 1'b1;
            end
            WARNING: begin
                road_red     = 1'b0;
                road_yellow  = 1'b1;
                buzzer       = 1'b1;
                warning_lamp = blink[2];
            end
            GATE_CLOSING: begin
                gate_close   = 1'b1;
                buzzer       = 1'b1;
                warning_lamp = blink[2];
            end
            TRAIN_PASS: begin
                buzzer       = 1'b1;
                warning_lamp = blink[2];
            end
            GATE_OPENING: begin
                gate_open    = 1'b1;
                buzzer       = 1'b1;
                warning_lamp = blink[2];
            end
            default: begin                               // FAULT
                buzzer       = 1'b1;
                warning_lamp = 1'b1;
            end
        endcase
    end

endmodule
