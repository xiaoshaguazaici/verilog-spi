`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/02/07 15:11:15
// Design Name: 
// Module Name: spi_master_tb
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


module spi_master_tb();


reg     [ 7: 0]          tb_rd_data   ;
reg     [ 2: 0]          rd_bit_cnt   ;

reg                      sys_clk      ;
reg                      rst_n        ;
reg     [ 7: 0]          I_wt_data    ;
reg     [15: 0]          I_number     ;
wire    [ 7: 0]          O_rd_data    ;
wire                     O_data_wtrdy ;
wire                     O_spi_busy   ;
wire                     O_spi_rxdone ;
wire                     O_spi_done   ;
reg                      I_spi_en_once ;


wire  [15: 0] O_div_cnt;
wire  [ 2: 0] O_bit_cnt;

wire CS     ;
wire SCK    ;
wire MOSI   ;
reg  MISO   ;

localparam CPHA = 1;

spi_master#(
.CS_POL   (0            ),
.CPOL     (0            ),
.CPHA     (CPHA         ),
.CLK_IN   (50_000_000   ),
.SPI_CLK  (5_000_000    ),
.CS_DELAY (3            )
) 
spi_master(

.sys_clk      (sys_clk      ), 
.rst_n        (rst_n        ), 
.I_wt_data    (I_wt_data    ), 
.I_delay      (5000         ), //50 是一个us
.I_number     (I_number     ), 
.O_rd_data    (O_rd_data    ), 
.I_spi_en     (1            ), 
.I_spi_en_once(I_spi_en_once), 

.O_data_wtrdy (O_data_wtrdy ), 
.O_spi_busy   (O_spi_busy   ), 
.O_spi_rxdone (O_spi_rxdone ), 
.O_spi_done   (O_spi_done   ), 

.O_div_cnt    (O_div_cnt    ),
.O_bit_cnt    (O_bit_cnt    ),

.CS           (CS           ), 
.SCK          (SCK          ), 
.MOSI         (MOSI         ), 
.MISO         (MISO         )
);


always #10 sys_clk = !sys_clk;
initial begin
I_number   = 256;
MISO       = 0;
rd_bit_cnt = 0; 

sys_clk = 0;
rst_n   = 0;
#21;
rst_n = 1;



end


//I_spi_en_once
always @(posedge sys_clk or negedge rst_n) begin
    if(!rst_n)
        I_spi_en_once <= 'd0;
    else if(O_spi_busy == 'd0)
        I_spi_en_once <= 'd1;
    else
        I_spi_en_once <= 'd0;

end

//I_wt_data
always @(posedge sys_clk or negedge rst_n) begin
    if(!rst_n)
        I_wt_data <= 8'h00;
    else if(O_data_wtrdy)
        I_wt_data <= I_wt_data + 1'b1;
    else if(O_spi_done)
        I_wt_data <= 8'h00;
    else
        I_wt_data <= I_wt_data;

end

//rd_data change
//tb_rd_data

always @(posedge sys_clk or negedge rst_n) begin
    if(!rst_n)
        tb_rd_data <= 8'h00;
    else if(O_spi_rxdone)
        tb_rd_data <= tb_rd_data + 1'b1;
    else if(O_spi_done)
        tb_rd_data <= 8'h00;
    else
        tb_rd_data <= tb_rd_data;

end

//rd_bit_cnt  借助O_div_cnt


always @(posedge sys_clk or negedge rst_n) begin
    if(CPHA == 0)begin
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


// always @(posedge SCK or negedge SCK) begin
//     if(CPHA == 0)begin
//         if(SCK == 1)
//             rd_bit_cnt <= rd_bit_cnt + 1'b1;
//         else
//             rd_bit_cnt <= rd_bit_cnt;
//     end

//     else begin
//         if(SCK == 0)
//             rd_bit_cnt <= rd_bit_cnt + 1'b1;
//         else
//             rd_bit_cnt <= rd_bit_cnt;
//     end
// end

//miso
//输出在前面


always @(posedge sys_clk or negedge rst_n) begin
    if(CPHA == 0)begin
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

// always @(posedge SCK or negedge SCK) begin
//     if(CPHA == 0)begin
//         if(SCK == 1)
//             MISO = tb_rd_data[7-rd_bit_cnt];
//         else
//             MISO = MISO;
//     end

//     else begin
//         if(SCK == 0)
//             MISO = tb_rd_data[7-rd_bit_cnt];
//         else
//             MISO = MISO;
//     end
// end



endmodule
