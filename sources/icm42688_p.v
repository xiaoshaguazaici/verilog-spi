`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/02/27 20:01:56
// Design Name: 
// Module Name: icm42688_p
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


module icm42688_p#(
parameter CLK_IN = 50_000_000,
parameter FREQ   = 32000
)
(
//系统接口
input                                   sys_clk                         ,
input                                   rst_n                           ,

// // 调式接口
// output      [15: 0]                     O_div_cnt                       ,
// output      [ 2: 0]                     O_bit_cnt                       ,


// //数据接口

// output      [ 7: 0]                     value                           ,//O_rd_data就是这个
// output                                  value_en                        ,//可以用于判断                     

// output      [15: 0]                     o_accel_x                       ,
// output      [15: 0]                     o_accel_y                       ,
// output      [15: 0]                     o_accel_z                       ,
// output      [15: 0]                     o_gyro_x                        ,
// output      [15: 0]                     o_gyro_y                        ,
// output      [15: 0]                     o_gyro_z                        ,

// output                                  data_all_ok                     ,//数据可以读取

//器件接口
input                                   INT1                            ,
output                                  INT2                            ,



output                                  CS                              ,
output                                  SCK                             ,
output                                  MOSI                            ,//默认状态mosi都是0
input                                   MISO  




    );




//----------------------------------------------------------------------------
//可以引出到外部接口

// wire                                        rst_n                           ;

//调式接口
wire            [15: 0]                     O_div_cnt                       ;
wire            [ 2: 0]                     O_bit_cnt                       ;


//数据接口

wire            [ 7: 0]                     value                           ;//O_rd_data就是这个
wire                                        value_en                        ;//可以用于判断                     

wire            [15: 0]                     o_accel_x                       ;
wire            [15: 0]                     o_accel_y                       ;
wire            [15: 0]                     o_accel_z                       ;
wire            [15: 0]                     o_gyro_x                        ;
wire            [15: 0]                     o_gyro_y                        ;
wire            [15: 0]                     o_gyro_z                        ;

wire                                        data_all_ok                     ;//数据可以读取

wire                                        spi_en                          ;





















//----------------------------------------------------------------------------
//localparam
localparam CNT_MAX = CLK_IN/FREQ;

localparam IDLE         = 10'b0000_000_001;
localparam ID           = 10'b0000_000_010;
localparam RESET        = 10'b0000_000_100;
localparam PWR_ST       = 10'b0000_001_000;
localparam ACC_CFG      = 10'b0000_010_000;
localparam GRY_CFG      = 10'b0000_100_000;
localparam ACC_FLT      = 10'b0001_000_000;
localparam GRY_FLT      = 10'b0010_000_000;
localparam WAIT         = 10'b0100_000_000;
localparam DATA         = 10'b1000_000_000;
//----------------------------------------------------------------------------
//paramter


//----------------------------------------------------------------------------
//reg


reg             [ 9: 0]                     c_state        ;
reg             [ 9: 0]                     n_state        ; 

reg                                         I_cmd_en_once  ;

reg             [3 : 0]                     I_method       ;
reg             [7 : 0]                     I_reg_data     ;//注意寄存器读写加+1
reg             [7 : 0]                     I_wt_data      ;

reg             [23: 0]                     I_delay        ;
reg             [15: 0]                     I_number       ;



reg             [23: 0]                     tim_cnt        ;//50_000clk就是1ms
reg             [ 3: 0]                     byte_cnt       ;//数据共12个byte
reg             [ 2: 0]                     data_edge      ;

reg             [15: 0]                     data_reg [5:0];     // 6个轴的暂存寄存器
reg             [15: 0]                     accel_x, accel_y, accel_z;  // 加速度计 X/Y/Z
reg             [15: 0]                     gyro_x, gyro_y, gyro_z;     // 陀螺仪 X/Y/Z 
reg                                         r_data_all_ok;

//----------------------------------------------------------------------------
//wire

wire             [7 : 0]                   O_rd_data      ;

wire                                       O_cmd_rxdone   ;
wire                                       O_data_wtrdy   ;

wire                                       O_cmd_done     ;
wire                                       O_cmd_busy     ;
wire                                       byte_ok        ;

                   

//----------------------------------------------------------------------------
//assign
assign INT1 = 1'dz;
assign INT2 = 1'd0;
assign value_en = O_cmd_rxdone;
assign value = O_rd_data;
assign byte_ok = !data_edge[2] & data_edge[1];



assign o_accel_x = accel_x;
assign o_accel_y = accel_y;
assign o_accel_z = accel_z;
assign o_gyro_x  = gyro_x ;
assign o_gyro_y  = gyro_y ;
assign o_gyro_z  = gyro_z ;
assign data_all_ok = r_data_all_ok;

//----------------------------------------------------------------------------
//always
//1000hz生成器
always @(posedge sys_clk or negedge rst_n) begin
        if(!rst_n)
                tim_cnt <= 'd0;
        else if(tim_cnt == CNT_MAX - 1'b1)
                tim_cnt <= 'd0; 
        else
                tim_cnt <= tim_cnt + 1'b1;   
end
//byte数据上升沿
always @(posedge sys_clk or negedge rst_n) begin
        if(!rst_n)
                data_edge <= 'd0;
        else
                data_edge <= {data_edge[1:0],value_en};
end

//byte计数器 0-11？
always @(posedge sys_clk or negedge rst_n) begin
        if(!rst_n)
                byte_cnt <= 'd0;
        else if(byte_ok)begin
                if(byte_cnt == 'd11)
                        byte_cnt <= 'd0;  
                else
                        byte_cnt <= byte_cnt + 1'b1;    
        end

end


//enddata
integer i;
always @(posedge sys_clk or negedge rst_n) begin
        if(!rst_n)begin
                for (i = 0; i < 6; i = i + 1)
                        data_reg[i] <= 16'd0;

        end
        else if(byte_ok)begin
                case (byte_cnt)
                // 加速度计 X轴：高8位
                4'd0: data_reg[0][15:8] <= O_rd_data;
                // 加速度计 X轴：低8位
                4'd1: data_reg[0][7:0]  <= O_rd_data;
                
                // 加速度计 Y轴：高8位
                4'd2: data_reg[1][15:8] <= O_rd_data;
                // 加速度计 Y轴：低8位
                4'd3: data_reg[1][7:0]  <= O_rd_data;
                
                // 加速度计 Z轴：高8位
                4'd4: data_reg[2][15:8] <= O_rd_data;
                // 加速度计 Z轴：低8位
                4'd5: data_reg[2][7:0]  <= O_rd_data;
                
                // 陀螺仪 X轴：高8位
                4'd6: data_reg[3][15:8] <= O_rd_data;
                // 陀螺仪 X轴：低8位
                4'd7: data_reg[3][7:0]  <= O_rd_data;
                
                // 陀螺仪 Y轴：高8位
                4'd8: data_reg[4][15:8] <= O_rd_data;
                // 陀螺仪 Y轴：低8位
                4'd9: data_reg[4][7:0]  <= O_rd_data;
                
                // 陀螺仪 Z轴：高8位
                4'd10: data_reg[5][15:8] <= O_rd_data;
                // 陀螺仪 Z轴：低8位
                4'd11: data_reg[5][7:0]  <= O_rd_data;
                endcase

        end
        

end







//数据寄存
always @(posedge sys_clk or negedge rst_n) begin
        if(!rst_n)
                {accel_x, accel_y, accel_z, gyro_x, gyro_y, gyro_z} <= 96'd0;
        else if(byte_ok && byte_cnt == 'd11)
                {accel_x, accel_y, accel_z, gyro_x, gyro_y, gyro_z} <= {
                        data_reg[0], data_reg[1], data_reg[2],
                        data_reg[3], data_reg[4], data_reg[5]
                };

end




//数据ok标志
always @(posedge sys_clk or negedge rst_n) begin
        if(!rst_n)
                r_data_all_ok <= 'd0;
        else if(byte_ok && byte_cnt == 'd11)
                r_data_all_ok <= 'd1;  
        else
                r_data_all_ok <= 'd0;  
end


//----------------------------------------------------------------------------  
//三段状态机

//1、状态转移
always @(posedge sys_clk or negedge rst_n) begin
        if(!rst_n)
                c_state <= IDLE;
        else
                c_state <= n_state;
end
//2.状态转换
always @(*) begin
        case(c_state)
        IDLE:begin
            if(!O_cmd_busy)
                n_state <= ID;
            else
                n_state <= IDLE;
        end

        ID     :begin
            if(O_cmd_done)
                n_state <= RESET;
            else
                n_state <= ID;
        end
        RESET  :begin
            if(O_cmd_done)
                n_state <= PWR_ST;
            else
                n_state <= RESET;
        end
        PWR_ST :begin
            if(O_cmd_done)
                n_state <= ACC_CFG;
            else
                n_state <= PWR_ST;
        end
        ACC_CFG:begin
            if(O_cmd_done)
                n_state <= GRY_CFG;
            else
                n_state <= ACC_CFG;
        end

        GRY_CFG:begin
            if(O_cmd_done)
                n_state <= ACC_FLT;
            else
                n_state <= GRY_CFG;
        end

        ACC_FLT:begin
            if(O_cmd_done)
                n_state <= GRY_FLT;
            else
                n_state <= ACC_FLT;
        end

        GRY_FLT:begin
            if(O_cmd_done)
                n_state <= DATA;    
            else
                n_state <= GRY_FLT;
        end



        WAIT:begin
            if(tim_cnt == CNT_MAX - 1'b1)
                n_state <= DATA;
            else
                n_state <= WAIT;
        end
        DATA:begin
            if(O_cmd_done)
                n_state <= WAIT;
            else
                n_state <= DATA;
        end
        default :n_state <= IDLE;
        endcase
end
//3.状态输出
always @(posedge sys_clk or negedge rst_n) begin
        if(!rst_n)begin
                I_cmd_en_once <= 'd0;
                I_method      <= 'd0;
                I_reg_data    <= 'd0;
                I_wt_data     <= 'd0;
                I_delay       <= 'd0;
                I_number      <= 'd0;

        end
        else begin
                case(c_state)
                        IDLE:begin
                                I_cmd_en_once <= 'd0;
                                I_method      <= 'd0;
                                I_reg_data    <= 'd0;
                                I_wt_data     <= 'd0;
                                I_delay       <= 'd0;
                                I_number      <= 'd0;

                        end
                        ID  :begin
                                I_wt_data     <= 8'h00;
                                I_method      <= 4'b0001;
                                I_reg_data    <= 8'hf5;
                                //I_delay       <= 'd10;
                                 I_delay       <= 'd500_000;//50ms   d500_000
                                I_number      <= 'd2;
                                if(O_cmd_done)
                                        I_cmd_en_once <= 'd0;
                                else
                                        I_cmd_en_once <= 'd1;








                        end

                        RESET  :begin
                                I_wt_data     <= 8'h01;
                                I_cmd_en_once <= 'd1;
                                I_method      <= 4'b0100;
                                I_reg_data    <= 8'h11;
                                //I_delay       <= 'd10;
                                I_delay       <= 'd2500_000;//50ms
                                I_number      <= 'd2;

                                if(O_cmd_done)
                                        I_cmd_en_once <= 'd0;
                                else
                                        I_cmd_en_once <= 'd1;
                        end
                        PWR_ST :begin
                                I_wt_data     <= 8'h0a;
                                I_cmd_en_once <= 'd1;
                                I_method      <= 4'b0100;
                                I_reg_data    <= 8'h4e;
                                //I_delay       <= 'd10;
                                I_delay       <= 'd500_000;//50ms
                                I_number      <= 'd2;

                                if(O_cmd_done)
                                        I_cmd_en_once <= 'd0;
                                else
                                        I_cmd_en_once <= 'd1;
                        end
                        ACC_CFG:begin
                                I_wt_data     <= 8'he1;
                                I_cmd_en_once <= 'd1;
                                I_method      <= 4'b0100;
                                I_reg_data    <= 8'h4f;//0x1f
                                //I_delay       <= 'd10;
                                I_delay       <= 'd500_000;
                                I_number      <= 'd2;

                                if(O_cmd_done)
                                        I_cmd_en_once <= 'd0;
                                else
                                        I_cmd_en_once <= 'd1;
                        end

                        GRY_CFG:begin
                                I_wt_data     <= 8'h61;
                                I_cmd_en_once <= 'd1;
                                I_method      <= 4'b0100;
                                I_reg_data    <= 8'h50;//0x1f
                                //I_delay       <= 'd10;
                                I_delay       <= 'd500_000;
                                I_number      <= 'd2;

                                if(O_cmd_done)
                                        I_cmd_en_once <= 'd0;
                                else
                                        I_cmd_en_once <= 'd1;
                        end

                        ACC_FLT:begin
                                I_wt_data     <= 8'h10;
                                I_cmd_en_once <= 'd1;
                                I_method      <= 4'b0100;
                                I_reg_data    <= 8'h51;//0x1f
                                //I_delay       <= 'd10;
                                I_delay       <= 'd500_000;
                                I_number      <= 'd2;

                                if(O_cmd_done)
                                        I_cmd_en_once <= 'd0;
                                else
                                        I_cmd_en_once <= 'd1;
                        end

                        GRY_FLT:begin
                                I_wt_data     <= 8'h11;
                                I_cmd_en_once <= 'd1;
                                I_method      <= 4'b0100;
                                I_reg_data    <= 8'h52;//0x1f
                                //I_delay       <= 'd10;
                                I_delay       <= 'd500_000;
                                I_number      <= 'd2;

                                if(O_cmd_done)
                                        I_cmd_en_once <= 'd0;
                                else
                                        I_cmd_en_once <= 'd1;
                        end

                        
                        WAIT:begin
                                I_cmd_en_once <= 'd0;
                                I_method      <= 'd0;
                                I_reg_data    <= 'd0;
                                I_wt_data     <= 'd0;
                                I_delay       <= 'd0;
                                I_number      <= 'd0;

                                I_cmd_en_once <= 'd0;

                        end
                        //一下子读6axis数据
                        DATA:begin
                                I_wt_data     <= 'd0;
                                I_cmd_en_once <= 'd1;
                                I_method      <= 4'b0010;
                                I_reg_data    <= 8'h9f;//0x1f
                                I_delay       <= 'd100;
                                I_number      <= 'd13;

                                if(O_cmd_done)
                                        I_cmd_en_once <= 'd0;
                                else
                                        I_cmd_en_once <= 'd1;

                        end
                        default:;
                        endcase   
        end
        
end

//----------------------------------------------------------------------------  


spi_cmd#(
    .CS_POL       (0         )              ,//CS极性
    .CPOL         (0         )              ,//sck极性  1 空闲时为高 
    .CPHA         (1         )              ,//sck相位

    .CLK_IN       (50_000_000)              ,//输入系统时钟
    .SPI_CLK      (5_000_000 )              ,//spi时钟
    .CS_DELAY     (5         )              ,//CS延时

    .DUMMY        (0         )           
)spi_cmd(
//系统接口
.sys_clk      (sys_clk          ) ,
.rst_n        (rst_n            ) ,

//数据接口
.I_method     (I_method         ) ,//读写方式 
.I_reg_data   (I_reg_data       ) ,//在读写模式里面记得加1 或者直接定义好   注意，提前准备好第一帧的数据放在wire线上
.I_wt_data    (I_wt_data        ) ,
.O_rd_data    (O_rd_data        ) ,
.I_delay      (I_delay          ) ,
.I_number     (I_number         ) ,
//控制接口
.I_cmd_en      (1               ),//spi_cmd使能
.I_cmd_en_once (I_cmd_en_once   ),//spi一次使能，需要一个上升沿
.O_data_wtrdy  (O_data_wtrdy    ),//用于发下一帧数据的使能信号，判断它来进行获取下一步数据       第一个bit结束（下降沿）发一个周期的en    重点，数据锁存在第二个bit的下降沿 ，这是你的准备时间 
.O_cmd_busy    (O_cmd_busy      ),//用于判断可不可以开始
.O_cmd_rxdone  (O_cmd_rxdone    ),//判断它获取读的数据                                        会和数据一直输出同边沿
.O_cmd_done    (O_cmd_done      ),//慢busy一个时钟周期，busy拉低，它拉高

//调试接口
.O_div_cnt     (O_div_cnt       ),
.O_bit_cnt     (O_bit_cnt       ),

//器件接口
.CS            (CS              ),
.SCK           (SCK             ),
.MOSI          (MOSI            ),//默认状态mosi都是0
.MISO          (MISO            )

    );




ila_0 MYILA (
	.clk(sys_clk), // input wire clk


	.probe0(value_en), // input wire [0:0]  probe0  
	.probe1(c_state), // input wire [8:0]  probe1 
	.probe2(o_accel_x), // input wire [15:0]  probe2 
	.probe3(o_accel_y), // input wire [15:0]  probe3 
	.probe4(o_accel_z), // input wire [15:0]  probe4 
	.probe5(o_gyro_x ), // input wire [15:0]  probe5 
	.probe6(o_gyro_y ), // input wire [15:0]  probe6 
	.probe7(o_gyro_z ), // input wire [15:0]  probe7 
	.probe8(data_all_ok), // input wire [0:0]  probe8 
	.probe9(value) // input wire [0:0]  probe9
);

// vio_0 MYVIO (
//   .clk(sys_clk),                // input wire clk
//   .probe_out0(rst_n)  // output wire [0 : 0] probe_out0
// );


endmodule
