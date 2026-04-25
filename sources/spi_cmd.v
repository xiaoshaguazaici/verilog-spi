`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/02/27 20:20:03
// Design Name: 
// Module Name: spi_cmd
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

//注意这里面有dummy，要看器件有没有dummy

module spi_cmd#(
    parameter CS_POL                =               0                       ,//CS极性
    parameter CPOL                  =               0                       ,//sck极性  1 空闲时为高 
    parameter CPHA                  =               1                       ,//sck相位

    parameter CLK_IN                =               50_000_000              ,//输入系统时钟
    parameter SPI_CLK               =               5_000_000               ,//spi时钟
    parameter CS_DELAY              =               5                       ,//CS延时

    parameter DUMMY                 =               1                    
)(
    //系统接口
    input                                   sys_clk                         ,
    input                                   rst_n                           ,

    //数据接口
    input      [3 : 0]                      I_method                        ,//读写方式 
    input      [7 : 0]                      I_reg_data                      ,//在读写模式里面记得加1 或者直接定义好   注意，提前准备好第一帧的数据放在wire线上
    input      [7 : 0]                      I_wt_data                       ,
    output     [7 : 0]                      O_rd_data                       ,
    input      [23: 0]                      I_delay                         ,
    input      [15: 0]                      I_number                        ,

    //控制接口
    input                                   I_cmd_en                        ,//spi_cmd使能
    input                                   I_cmd_en_once                   ,//spi一次使能，需要一个上升沿
    output                                  O_data_wtrdy                    ,//用于发下一帧数据的使能信号，判断它来进行获取下一步数据       第一个bit结束（下降沿）发一个周期的en    重点，数据锁存在第二个bit的下降沿 ，这是你的准备时间 
    output                                  O_cmd_busy                      ,//用于判断可不可以开始
    output                                  O_cmd_rxdone                    ,//判断它获取读的数据                                        会和数据一直输出同边沿
    output                                  O_cmd_done                      ,//慢busy一个时钟周期，busy拉低，它拉高

    //调式接口
    output      [15: 0]                     O_div_cnt                       ,
    output      [ 2: 0]                     O_bit_cnt                       ,

    //器件接口
    output                                  CS                              ,
    output                                  SCK                             ,
    output                                  MOSI                            ,//默认状态mosi都是0
    input                                   MISO  


    );


//----------------------------------------------------------------------------
//localparam
localparam IDLE         = 7'b000_0001;
localparam GET_CMD      = 7'b000_0010;
localparam SIGN_RD      = 7'b000_0100;
localparam MUT_RD       = 7'b000_1000;
localparam SIGN_WT      = 7'b001_0000;
localparam MUT_WT       = 7'b010_0000;
localparam FINISH       = 7'b100_0000;
//----------------------------------------------------------------------------
//paramter


//----------------------------------------------------------------------------
//reg
reg       [ 6: 0]       c_state         ;
reg       [ 6: 0]       n_state         ;
reg       [ 2: 0]       r3_I_cmd_en     ;
reg       [ 2: 0]       r3_O_spi_done   ;
 
reg       [7 : 0]       r_O_rd_data     ;
reg       [23: 0]       r_I_delay       ;
reg       [15: 0]       r_I_number      ;
reg                     ro_O_cmd_busy   ;
reg                     I_spi_en_once   ;  
reg                     ro_O_cmd_done   ;
reg                     wr_state        ;//默认读 ，读为1 写为0
reg       [ 7: 0]       sign_rx_data    ;
reg       [ 7: 0]       mult_rx_data    ;
reg       [ 7: 0]       ro_rd_data      ;
reg       [ 7: 0]       ro_wt_data      ;    
reg       [ 2: 0]       rd_ok_cnt       ;
reg                     ro_ctrl_rx_done ;
reg       [15: 0]       mult_data_cnt   ;
reg       [ 2: 0]       r3_wt_rdy       ;
//----------------------------------------------------------------------------
//wire
wire                 start_en           ;
wire                 O_spi_busy         ;
wire                 O_spi_done         ;
wire                 sw_en              ;
wire     [ 7: 0]     spi_wt_data        ;
wire     [ 7: 0]     spi_rd_data        ;
wire                 spi_rx_done        ;
wire                 wt_rdy             ;
wire                 wi_mosi            ;
//----------------------------------------------------------------------------
//assign
assign start_en     = !r3_I_cmd_en[2] && r3_I_cmd_en[1];
assign sw_en        = !r3_O_spi_done[2] && r3_O_spi_done[1];
assign O_cmd_busy   = ro_O_cmd_busy   ;
assign O_cmd_done   = ro_O_cmd_done   ;
assign spi_wt_data  = ro_wt_data      ;
assign O_rd_data    = ro_rd_data      ;
assign O_cmd_rxdone = ro_ctrl_rx_done ;
assign wt_rdy       = !r3_wt_rdy[2] && r3_wt_rdy[1];
assign MOSI         = wi_mosi         ;
 //----------------------------------------------------------------------------
//always



always @(posedge sys_clk or negedge rst_n) begin
        if(!rst_n)
                r3_I_cmd_en <= 'd0;
        else
                r3_I_cmd_en <= {r3_I_cmd_en[1:0],I_cmd_en_once};
end

always @(posedge sys_clk or negedge rst_n) begin
        if(!rst_n)
                r3_O_spi_done <= 'd0;
        else
                r3_O_spi_done <= {r3_O_spi_done[1:0],O_spi_done};
end

always @(posedge sys_clk or negedge rst_n) begin
        if(!rst_n)
                r3_wt_rdy <= 'd0;
        else
                r3_wt_rdy <= {r3_wt_rdy[1:0],O_data_wtrdy};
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
            if(start_en && I_cmd_en && !O_spi_busy)
                n_state <= GET_CMD;
            else
                n_state <= IDLE;
        end
        GET_CMD:begin
            if(1)begin
                if(I_method == 4'b0001)
                    n_state <= SIGN_RD;
                else if(I_method == 4'b0010)
                    n_state <= MUT_RD; 
                else if(I_method == 4'b0100)
                    n_state <= SIGN_WT; 
                else if(I_method == 4'b1000)
                    n_state <= MUT_WT; 
                else
                    n_state <= IDLE;
            end
            else
                    n_state <= IDLE;
        end
        SIGN_RD:begin
            if(sw_en)//done的边沿信号
                n_state <= FINISH;
            else
                n_state <= SIGN_RD;

        end

        MUT_RD   :begin
            if(sw_en)//done的边沿信号
                n_state <= FINISH;
            else
                n_state <= MUT_RD;
        end


        SIGN_WT:begin
            if(sw_en)//done的边沿信号
                n_state <= FINISH;
            else
                n_state <= SIGN_WT;
        end
        MUT_WT:begin
            if(sw_en)//done的边沿信号
                n_state <= FINISH;
            else
                n_state <= MUT_WT;
        end
        FINISH:begin
            n_state <= IDLE;
        end

        default :n_state <= IDLE;
        endcase
end
//3.状态输出
always @(posedge sys_clk or negedge rst_n) begin
        if(!rst_n)begin

            r_O_rd_data     <= 'd0;
            r_I_delay       <= 'd0;
            r_I_number      <= 'd0;
            ro_O_cmd_busy   <= 'd0;
            I_spi_en_once   <= 'd0;
            ro_O_cmd_done   <= 'd0;
            wr_state        <= 'd1;
            sign_rx_data    <= 'd0;
            mult_rx_data    <= 'd0;
            ro_rd_data      <= 'd0;
            ro_wt_data      <= 'd0;
            rd_ok_cnt       <= 'd0;
            ro_ctrl_rx_done <= 'd0;
            mult_data_cnt   <= 'd0;

        end
        else begin
                case(c_state)
                        IDLE:begin
                            r_O_rd_data     <= 'd0;
                            r_I_delay       <= 'd0;
                            r_I_number      <= 'd0;
                            ro_O_cmd_busy   <= 'd0;
                            I_spi_en_once   <= 'd0;
                            ro_O_cmd_done   <= 'd0;
                            wr_state        <= 'd1;
                            sign_rx_data    <= 'd0;
                            mult_rx_data    <= 'd0;
                            ro_rd_data      <= 'd0;
                            ro_wt_data      <= 'd0;
                            rd_ok_cnt       <= 'd0;
                            ro_ctrl_rx_done <= 'd0;
                            mult_data_cnt   <= 'd0;
                        end
                        GET_CMD:begin
                                ro_O_cmd_busy <= 'd1;
                                I_spi_en_once <= 'd1;

                                ro_wt_data  <= I_reg_data      ;//这里就把第一帧数据发出去了
                                r_I_delay    <= I_delay         ;

                            if(I_method[0])//不行就用边沿信号
                                r_I_number   <= DUMMY + 2;//寄存器占了一个
                            else if(I_method[2])
                                r_I_number   <= 2;//寄存器占了一个
                            else if(I_method[1])
                                r_I_number   <= I_number;//寄存器占了一个
                            else if(I_method[3])
                                r_I_number   <= I_number;//寄存器占了一个
                            else
                                r_I_number   <= 'd0;
                        end
                        SIGN_RD:begin
                            I_spi_en_once     <= 'd0;
                            wr_state          <= 'd1;
                        //ro_rd_data
                            ro_rd_data <= sign_rx_data;
                        //rd_ok_cnt
                            if(spi_rx_done)
                                if(rd_ok_cnt == DUMMY + 1'b1)
                                    rd_ok_cnt <= rd_ok_cnt;
                                else
                                    rd_ok_cnt <= rd_ok_cnt + 1'b1;
                            else
                                rd_ok_cnt <= rd_ok_cnt;

                        //sign_rx_data
                            if(spi_rx_done && (rd_ok_cnt == DUMMY + 1'b1))
                               sign_rx_data <= spi_rd_data;
                            else
                                sign_rx_data <= sign_rx_data;
                        //ro_ctrl_rx_done
                            if(spi_rx_done && (rd_ok_cnt == DUMMY + 1'b1))
                               ro_ctrl_rx_done <= 1'b1;
                            else
                               ro_ctrl_rx_done <= 1'b0;

                        //注意这里也要发送0X00才可以收到数据
                        //ro_wt_data
                            if(O_data_wtrdy)
                                ro_wt_data <= 'd0;
                            else
                                ro_wt_data <= ro_wt_data;     

                        end
                        MUT_RD   :begin
                            I_spi_en_once     <= 'd0;
                            wr_state          <= 'd1;
                            ro_rd_data <= mult_rx_data;

                        //rd_ok_cnt
                            if(spi_rx_done)
                                if(rd_ok_cnt == DUMMY + 1'b1)
                                    rd_ok_cnt <= rd_ok_cnt;
                                else
                                    rd_ok_cnt <= rd_ok_cnt + 1'b1;
                            else
                                rd_ok_cnt <= rd_ok_cnt;

                        //mut_rd_data
                            if(spi_rx_done && (rd_ok_cnt == DUMMY + 1'b1))
                                mult_rx_data <= spi_rd_data;//////////////////////////////////
                            else
                                mult_rx_data <= mult_rx_data;

                        //mut_data_cnt
                            if(spi_rx_done && (rd_ok_cnt == DUMMY + 1'b1))//比数据要慢加1或者后面再-1，现在先不变 //这里没用，真正的控制在spi_master里面
                               mult_data_cnt <= mult_data_cnt + 1'b1;
                            else
                                mult_data_cnt <= mult_data_cnt;

                        //ro_ctrl_rx_done
                            if(spi_rx_done && (rd_ok_cnt == DUMMY + 1'b1))
                               ro_ctrl_rx_done <= 1'b1;
                            else
                               ro_ctrl_rx_done <= 1'b0;

                        //注意这里也要发送0X00才可以收到数据
                        //ro_wt_data

                            if(O_data_wtrdy)
                                ro_wt_data <= 'd0;
                            else
                                ro_wt_data <= ro_wt_data;  

                        end

                        SIGN_WT:begin
                            I_spi_en_once     <= 'd0;
                            wr_state          <= 'd0;
                        //ro_wt_data
                            if(wt_rdy)
                                ro_wt_data <= I_wt_data;
                            else
                                ro_wt_data <= ro_wt_data;  



                        end

                        MUT_WT:begin
                            I_spi_en_once     <= 'd0;
                            wr_state          <= 'd0;
                        //ro_wt_data
                            if(wt_rdy)
                                ro_wt_data <= I_wt_data;
                            else
                                ro_wt_data <= ro_wt_data;  
                        end


                        
                        FINISH:begin
                            wr_state        <= 1'b1;
                            ro_O_cmd_busy   <= 1'b0;
                            ro_O_cmd_done   <= 1'b1;
                        end


                        default:;
                        endcase   
        end
        
end

//----------------------------------------------------------------------------  
















spi_master#(
.CS_POL   (CS_POL       ),
.CPOL     (CPOL         ),
.CPHA     (CPHA         ),
.CLK_IN   (CLK_IN       ),
.SPI_CLK  (SPI_CLK      ),
.CS_DELAY (CS_DELAY     )
) 
spi_master(

.sys_clk      (sys_clk      ), 
.rst_n        (rst_n        ), 

.I_wt_data    (spi_wt_data  ), 
.I_delay      (r_I_delay    ), //50 是一个us
.I_number     (r_I_number   ), 
.O_rd_data    (spi_rd_data  ), 
.I_spi_en     (1            ), 
.I_spi_en_once(I_spi_en_once), 

.O_data_wtrdy (O_data_wtrdy ), 
.O_spi_busy   (O_spi_busy   ), 
.O_spi_rxdone (spi_rx_done  ), 
.O_spi_done   (O_spi_done   ), 

.O_div_cnt    (O_div_cnt    ),
.O_bit_cnt    (O_bit_cnt    ),

.CS           (CS           ), 
.SCK          (SCK          ), 
.MOSI         (wi_mosi      ), 
.MISO         (MISO         )
);
endmodule
