`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/02/28 17:17:55
// Design Name: 
// Module Name: icm42688_p_tb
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


module icm42688_p_tb();
// 参数定义
localparam CLK_PERIOD = 20; // 50MHz -> 20ns
localparam SIM_TIME = 500_000; // 仿真时间 500us
localparam CPHA = 1;
// 信号定义
reg                                 sys_clk;
reg                                 rst_n;

// 器件接口
wire                                CS          ;
wire                                SCK         ;
wire                                MOSI        ;
reg                                 MISO        ;
wire    [15: 0]                     O_div_cnt;
wire    [ 2: 0]                     O_bit_cnt;
wire    [ 7: 0]                     value      ;
wire                                value_en   ;   
reg     [ 7: 0]                     tb_rd_data      ;
reg     [ 2: 0]                     rd_bit_cnt      ;
reg     [ 2: 0]                     edge_look       ;

reg                                 ok;

wire    [15: 0]                     axi_data[0:5];
wire                                data_all_ok;
// 时钟生成
initial begin
    sys_clk = 0;
    forever #(CLK_PERIOD/2) sys_clk = ~sys_clk;
end

// 复位生成
initial begin
    MISO = 1;
    rst_n = 0;
    #100;
    rst_n = 1;



end


always @(posedge sys_clk or negedge rst_n) begin
    if(!rst_n)
        ok <='d0;
    else if(O_bit_cnt == 'd7 && SCK ==1)
        ok <='d1;
    else if(CS)
        ok <='d0;
    else
        ok <=ok;   


end









//rd_data change
//tb_rd_data

always @(posedge sys_clk or negedge rst_n) begin
    if(!rst_n)
        tb_rd_data <= 8'h00;
    else if(value_en)
        tb_rd_data <= tb_rd_data + 1'b1;
    else if(CS)
        tb_rd_data <= 8'h00;
    else
        tb_rd_data <= tb_rd_data;

end

//rd_bit_cnt  借助O_div_cnt


always @(posedge sys_clk or negedge rst_n) begin
    if(!rst_n)
        rd_bit_cnt <= 'd0;
        if(ok)begin
            if(CPHA == 1)begin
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
        else
            rd_bit_cnt <= 'd0;

end



always @(posedge sys_clk or negedge rst_n) begin
    if(!rst_n)
        MISO <= 'd0;
    else if(ok)begin
        if(CPHA == 0)begin
            if(O_div_cnt == 'd4)
                MISO = tb_rd_data[7-rd_bit_cnt];
            else
                MISO = MISO;

        end

        else begin
            if(O_div_cnt == 'd0)
                MISO = tb_rd_data[7-rd_bit_cnt];
            else
                MISO = MISO;
        end
    end
    else
        MISO <= 'd0;

end



always @(posedge sys_clk or negedge rst_n) begin
    if(!rst_n)
        edge_look <= 'd0;
    else
        edge_look <= {edge_look[1:0],value_en};
    
end
// 打印value值（当value_en为高时）
// 只在value_en上升沿触发一次
always @(posedge sys_clk) begin
    if(!edge_look[2]&&edge_look[1])begin
        $display("Time = %t, value_en is high, value = 0x%h (hex), %d (dec)", 
              $time, value, value);
    end

end

















// 实例化被测试模块
icm42688_p #(
    .CLK_IN(50_000_000),
    .FREQ(1000)  // 1ms周期
) uut (
    .sys_clk    (sys_clk),
    .rst_n      (rst_n),
    
    .value    (value   ),
    .value_en (value_en),


    .o_accel_x (axi_data[0]),
    .o_accel_y (axi_data[1]),
    .o_accel_z (axi_data[2]),
    .o_gyro_x  (axi_data[3]),
    .o_gyro_y  (axi_data[4]),
    .o_gyro_z  (axi_data[5]),
    .data_all_ok(data_all_ok),







    .INT1       (1'bz),
    .INT2       (),
    .O_div_cnt  (O_div_cnt),
    .O_bit_cnt  (O_bit_cnt),
    .CS         (CS),
    .SCK        (SCK),
    .MOSI       (MOSI),
    .MISO       (MISO)
);



endmodule
