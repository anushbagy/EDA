`include "config.svh"

module lab_top
# (
    parameter  clk_mhz       = 50,
               w_key         = 4,
               w_sw          = 8,
               w_led         = 8,
               w_digit       = 8,
               w_gpio        = 100,

               screen_width  = 640,
               screen_height = 480,
               cube_speed =    20,
               cube_size  =    30,
               w_red         = 4,
               w_green       = 4,
               w_blue        = 4,

               w_x           = $clog2 ( screen_width  ),
               w_y           = $clog2 ( screen_height )
)
(
    input                        clk,
    input                        slow_clk,
    input                        rst,

    // Keys, switches, LEDs

    input        [w_key   - 1:0] key,
    input        [w_sw    - 1:0] sw,
    output logic [w_led   - 1:0] led,

    // A dynamic seven-segment display

    output logic [          7:0] abcdefgh,
    output logic [w_digit - 1:0] digit,

    // Graphics

    input        [w_x     - 1:0] x,
    input        [w_y     - 1:0] y,

    output logic [w_red   - 1:0] red,
    output logic [w_green - 1:0] green,
    output logic [w_blue  - 1:0] blue,
    output logic [7:0] cactus_offset_y,
    logic [300:0] pixel,
    logic [23:0] cnt,
    logic [w_x-1:0] cube_x,
    logic [w_y-1:0] cube_y,
    logic matched,
    logic collision,
    logic [3:0] t_note,
    logic [3:0] target_note,
    logic [19:0] t_cnt,
    logic success,

    // Microphone, sound output and UART

    input        [         23:0] mic,
    output       [         15:0] sound,

    input                        uart_rx,
    output                       uart_tx,


    inout        [w_gpio  - 1:0] gpio
);


    assign sound      = '0;
    assign uart_tx    = '1;


    wire [w_digit - 1:0] dots = '0;
    localparam w_number = w_digit * 4;
    localparam  no_note = 12'b0;
    localparam INVALID_NOTE = 4'd15;
    localparam note_C = 4'd1; 

    logic [23:0] prev_mic;
    logic [19:0] counter;
    logic [19:0] distance;

    always_ff @ (posedge clk or posedge rst)
        if (rst)
        begin
            prev_mic <= '0;
            counter  <= '0;
            distance <= '0;
        end
        else
        begin
            prev_mic <= mic;

            if (  prev_mic [$left ( prev_mic )] == 1'b1
                & mic      [$left ( mic      )] == 1'b0 )
            begin
               distance <= counter;
               counter  <= 20'h0;
            end
            else if (counter != ~ 20'h0)
            begin
               counter <= counter + 20'h1;
            end
        end

    // Standard frequencies
    localparam freq_100_C  = 26163,
               freq_100_Cs = 27718,
               freq_100_D  = 29366,
               freq_100_Ds = 31113,
               freq_100_E  = 32963,
               freq_100_F  = 34923,
               freq_100_Fs = 36999,
               freq_100_G  = 39200,
               freq_100_Gs = 41530,
               freq_100_A  = 44000,
               freq_100_As = 46616,
               freq_100_B  = 49388;

    function [19:0] high_distance (input [18:0] freq_100);
       high_distance = clk_mhz * 1000 * 1000 / freq_100 * 103;
    endfunction

    function [19:0] low_distance (input [18:0] freq_100);
       low_distance = clk_mhz * 1000 * 1000 / freq_100 * 97;
    endfunction

    function [19:0] check_freq_single_range (input [18:0] freq_100, input [19:0] distance);
       check_freq_single_range =    distance > low_distance  (freq_100)
                                  & distance < high_distance (freq_100);
    endfunction

    function [19:0] check_freq (input [18:0] freq_100, input [19:0] distance);
       check_freq =   check_freq_single_range (freq_100 * 4 , distance)
                    | check_freq_single_range (freq_100 * 2 , distance)
                    | check_freq_single_range (freq_100     , distance);
    endfunction

    wire check_C  = check_freq (freq_100_C  , distance );
    wire check_Cs = check_freq (freq_100_Cs , distance );
    wire check_D  = check_freq (freq_100_D  , distance );
    wire check_Ds = check_freq (freq_100_Ds , distance );
    wire check_E  = check_freq (freq_100_E  , distance );
    wire check_F  = check_freq (freq_100_F  , distance );
    wire check_Fs = check_freq (freq_100_Fs , distance );
    wire check_G  = check_freq (freq_100_G  , distance );
    wire check_Gs = check_freq (freq_100_Gs , distance );
    wire check_A  = check_freq (freq_100_A  , distance );
    wire check_As = check_freq (freq_100_As , distance );
    wire check_B  = check_freq (freq_100_B  , distance );

    // Note detection
    always_ff @(posedge clk or posedge rst) begin
        if (rst) begin
            abcdefgh <= 8'b10011100;
            matched <= 0;
        end else begin
            if (check_C)  begin
                matched <= 1;
            end

        end
    end

    assign digit = w_digit' (1);

     // cubik moves
    always_ff @(posedge slow_clk or posedge rst) begin
        if (rst)
            cube_x <= 100;
        else if ((cube_x < screen_width - cube_size) && !(collision || (matched && cube_x >= screen_width - cube_size)))
            cube_x <= cube_speed + cube_x + 1;

    end


    always_ff @(posedge clk or posedge rst) begin
    if (rst) begin
        success <= 0;
    end else if (!success) begin
        if (cube_x >= screen_width - cube_size && matched) begin
            success <= 1;
        end
    end
end

    assign cube_y = 80 - cube_size;


    wire cube_touching_cactus = (cube_x + cube_size > 335) && (cube_x < 350) && 
                               (cube_y + cube_size > (70 - cactus_offset_y)) && 
                               (cube_y < (75 - cactus_offset_y));

//when collision occurs

always_ff @(posedge clk or posedge rst) begin
    if (rst) begin
        collision <= 0;
    end else if (!collision) begin 

    if (cube_touching_cactus && !matched) begin
    collision <= 1;
end
    end
end


   //design
     always_comb begin
    red   = 0;
    green = 0;
    blue  = 0;

    // success when reaches the end
    if(success)begin
        red   = 0;
        green = 255;
        blue  = 0;
    end
    // full screen red
   else if (collision) begin
        red   = 255;
        green = 0;
        blue  = 0;
    end
    else begin
        // mer platformy
        if (x > 0 && x < 480 && y > 0 && y < 50) begin
            red = 10;
            green = 10;
        end

        // cubik
        if (x >= cube_x && x < cube_x + cube_size &&
            y >= cube_y && y < cube_y + cube_size) begin
            red = 10;
            green = 0;
            blue = 10;
        end

        // cactus
        if (x > 350 && x < 375 && y > (50 - cactus_offset_y) && y < (90 - cactus_offset_y)) begin
            green = 32;
        end
        if (x > 335 && x < 350 && y > (70 - cactus_offset_y) && y < (75 - cactus_offset_y)) begin
            green = 32;
        end
        if (x > 335 && x < 341 && y > (75 - cactus_offset_y) && y < (90 - cactus_offset_y)) begin
            green = 32;
        end
        if (x > 375 && x < 390 && y > (70 - cactus_offset_y) && y < (75 - cactus_offset_y)) begin
            green = 32;
        end
        if (x > 385 && x < 390 && y > (75 - cactus_offset_y) && y < (90 - cactus_offset_y)) begin
            green = 32;
        end
    end
end
endmodule