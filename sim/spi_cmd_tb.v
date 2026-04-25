`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/02/28 17:33:26
// Design Name: 
// Module Name: spi_cmd_tb
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module spi_cmd_tb();

localparam CPOL = 0;
localparam CPHA = 1;


reg                   sys_clk         ;
reg                   rst_n           ;
reg     [ 7: 0]       I_wt_data       ;
reg                   I_cmd_en_once   ;
reg     [ 7: 0]       tb_rd_data      ;
reg     [ 2: 0]       rd_bit_cnt      ;

wire                  CS              ;
wire                  SCK             ;
wire                  MOSI            ;
reg                   MISO            ;


reg     [ 3: 0]       I_method        ;
reg     [ 7: 0]       I_reg_data      ;
reg     [23: 0]       I_delay         ;
reg     [15: 0]       I_number        ;



wire                  O_data_wtrdy    ;               
wire                  O_cmd_busy      ;               
wire                  O_cmd_rxdone    ;               
wire                  O_cmd_done      ;


wire     [15: 0]      O_div_cnt       ;
wire     [ 2: 0]      O_bit_cnt       ;
wire     [ 7: 0]      O_rd_data       ;


// 时钟生成
initial begin
    sys_clk = 0;
    forever #(20/2) sys_clk = ~sys_clk;
end

// 复位生成
initial begin
    rst_n = 0;
    #1000;
    rst_n = 1;

end

//mothod
initial begin
I_method   <= 4'b0001   ;
I_reg_data <= 8'h81     ;
I_delay    <= 500000        ;
I_number   <= 2         ;

end





//I_spi_en_once
always @(posedge sys_clk or negedge rst_n) begin
    if(!rst_n)
        I_cmd_en_once <= 'd0;
    else if(O_cmd_busy == 'd0)
        I_cmd_en_once <= 'd1;
    else if(O_cmd_busy == 'd1)
        I_cmd_en_once <= 'd0;
    else
        I_cmd_en_once <= 'd0;
end

//I_wt_data
always @(posedge sys_clk or negedge rst_n) begin
    if(!rst_n)
        I_wt_data <= 8'h00;
    else if(O_data_wtrdy)
        I_wt_data <= I_wt_data + 1'b1;
    else if(O_cmd_done)
        I_wt_data <= 8'h00;
    else
        I_wt_data <= I_wt_data;

end

//rd_data change
//tb_rd_data

always @(posedge sys_clk or negedge rst_n) begin
    if(!rst_n)
        tb_rd_data <= 8'h00;
    else if(O_cmd_rxdone)
        tb_rd_data <= tb_rd_data + 1'b1;
    else if(O_cmd_done)
        tb_rd_data <= 8'h00;
    else
        tb_rd_data <= tb_rd_data;

end

//rd_bit_cnt  借助O_div_cnt


always @(posedge sys_clk or negedge rst_n) begin
    if(!rst_n)
        rd_bit_cnt <= 'd0;

    else if(CPHA == 0)begin
        if(O_div_cnt == 'd4)
            rd_bit_cnt <= rd_bit_cnt + 1'b1;
        else
            rd_bit_cnt <= rd_bit_cnt;
    end

    else begin
        if(O_div_cnt == 'd9)
            rd_bit_cnt <= rd_bit_cnt + 1'b1;
        else
            rd_bit_cnt <= rd_bit_cnt;
    end
end



always @(posedge sys_clk or negedge rst_n) begin
    if(!rst_n)
        MISO <= 'd0;
    else if(CPHA == 0)begin
        if(O_div_cnt == 'd3)
            MISO = tb_rd_data[7-rd_bit_cnt];
        else
            MISO = MISO;

    end

    else begin
        if(O_div_cnt == 'd8)
            MISO = tb_rd_data[7-rd_bit_cnt];
        else
            MISO = MISO;
    end
end





spi_cmd #(
    .CS_POL   (0        ),
    .CPOL     (CPOL     ),
    .CPHA     (CPHA     ),
    .CLK_IN   (50000000 ),
    .SPI_CLK  (5000000  ),
    .CS_DELAY (10       ),
    .DUMMY    (0        )
) spi_cmd (
    .sys_clk         (sys_clk           ),
    .rst_n           (rst_n             ),
    
    .I_method        (I_method          ),
    .I_reg_data      (I_reg_data        ),
    .I_wt_data       (I_wt_data         ),
    .I_delay         (I_delay           ),
    .I_number        (I_number          ),

    .O_rd_data       (O_rd_data         ),

    .I_cmd_en        (1                 ),

    .I_cmd_en_once   (I_cmd_en_once     ),

    .O_data_wtrdy    (O_data_wtrdy      ),
    .O_cmd_rxdone    (O_cmd_rxdone      ),

    .O_cmd_busy      (O_cmd_busy        ),
    .O_cmd_done      (O_cmd_done        ),


    .O_div_cnt       (O_div_cnt         ),
    .O_bit_cnt       (O_bit_cnt         ),


    .CS              (CS                ),
    .SCK             (SCK               ),
    .MOSI            (MOSI              ),
    .MISO            (MISO              )
);

endmodule
