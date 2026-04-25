module spi_master#(

    parameter CS_POL                =               0                       ,//CS极性
    parameter CPOL                  =               0                       ,//sck极性  1 空闲时为高 
    parameter CPHA                  =               0                       ,//sck相位

    parameter CLK_IN                =               50_000_000              ,//输入系统时钟
    parameter SPI_CLK               =               5_000_000               ,//spi时钟
    parameter CS_DELAY              =               5                        //CS延时

)(

    //系统接口
    input                                   sys_clk                         ,
    input                                   rst_n                           ,

    //用户数据控制接口
    input      [7 : 0]                      I_wt_data                       ,//写数据的8位数据信号，注意如果只写一个数据的话，在一开始就要把数据给进去，先把第一帧数据准备好
    input      [23: 0]                      I_delay                         ,//CS完成以后还需要的delay时间
    input      [15: 0]                      I_number                        ,//读写数据的次数
    output     [7 : 0]                      O_rd_data                       ,//读数据的8位数据信号

    //状态控制接口
    input                                   I_spi_en                        ,//spi使能
    input                                   I_spi_en_once                   ,//spi一次使能，需要一个上升沿
    output                                  O_data_wtrdy                    ,//用于发下一帧数据的使能信号，判断它来进行获取下一步数据       第一个bit结束（下降沿）发一个周期的en    重点，数据锁存在第二个bit的下降沿 ，这是你的准备时间 
    output                                  O_spi_busy                      ,//用于判断可不可以开始
    output                                  O_spi_rxdone                    ,//判断它获取读的数据                                        会和数据一直输出同边沿
    output                                  O_spi_done                      ,


    //debug接口
    output      [15: 0]                     O_div_cnt                       ,
    output      [ 2: 0]                     O_bit_cnt                       ,

    //器件接口
    output                                  CS                              ,
    output                                  SCK                             ,
    output                                  MOSI                            ,//默认状态mosi都是0
    input                                   MISO                             
);

//----------------------------------------------------------------------------
//paramter
localparam IDLE          = 'd1 ;
localparam GET_INITDATA  = 'd2 ;//只获取了最开始发数据，还有控制信号
localparam CSF_DELAY_MSB = 'd3 ;//cs+data first
localparam BIT0          = 'd4 ;
localparam BIT1          = 'd5 ;
localparam BIT2          = 'd6 ;
localparam BIT3          = 'd7 ;
localparam BIT4          = 'd8 ;
localparam BIT5          = 'd9 ;
localparam BIT6          = 'd10;
localparam BIT7          = 'd11;
localparam CSE_DELAY     = 'd12;
localparam DELAY         = 'd13;

//----------------------------------------------------------------------------
//localparam
localparam DIV_CNT_MAX = CLK_IN/SPI_CLK;

//----------------------------------------------------------------------------
//reg
reg       [15: 0]       c_state       ;
reg       [15: 0]       n_state       ;
reg       [ 2: 0]       en_posedge    ; 
reg       [ 7: 0]       ri_I_wt_data  ;
reg       [23: 0]       ri_I_delay    ;
reg       [15: 0]       ri_I_number   ;
reg                     ro_spi_busy   ;
reg                     ro_cs         ;
reg                     ro_mosi       ;
reg       [ 3: 0]       delay_cs_cnt  ;
reg                     ro_sck        ;
reg       [ 2: 0]       bit_cnt       ;
reg       [15: 0]       div_cnt       ;
reg       [ 7: 0]       temp_rd_data  ;
reg                     ro_data_wtrdy ;
reg       [ 7: 0]       next_wt_data  ;
reg       [ 7: 0]       ro_rd_data    ;
reg                     ro_rx_done    ;
reg       [23: 0]       busy_delay    ;
reg                     ro_spi_done   ;
//----------------------------------------------------------------------------
//wire
wire                    wi_I_spi_en                 ;
wire                    wi_I_spi_en_once            ;
wire                    spi_en_ok                   ;
wire                    wi_miso                     ;
//----------------------------------------------------------------------------
//assign
assign wi_I_spi_en              = I_spi_en                          ;
assign wi_I_spi_en_once         = I_spi_en_once                     ;
assign spi_en_ok                = (!en_posedge[2]) && en_posedge[1] ;
assign O_spi_busy               = ro_spi_busy                       ;
assign CS                       = CS_POL?ro_cs:!ro_cs               ;
assign MOSI                     = ro_mosi                           ;
assign SCK                      = CPOL?!ro_sck:ro_sck               ;
assign wi_miso                  = MISO                              ;
assign O_data_wtrdy             = ro_data_wtrdy                     ;
assign O_rd_data                = ro_rd_data                        ;
assign O_spi_rxdone             = ro_rx_done                        ;
assign O_spi_done               = ro_spi_done                       ;

assign O_div_cnt = div_cnt;
assign O_bit_cnt = bit_cnt;
//----------------------------------------------------------------------------
//always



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
            //双en判断，注意给spi_en使能
            if(spi_en_ok && wi_I_spi_en)
                n_state <= GET_INITDATA;
            else
                n_state <= IDLE;
        end

        GET_INITDATA:begin
                n_state <= CSF_DELAY_MSB;
        end

        CSF_DELAY_MSB:begin
            if(delay_cs_cnt == CS_DELAY - 1'b1)
                n_state <= BIT0;
            else
                n_state <= CSF_DELAY_MSB;
        end
        BIT0:begin
            if(div_cnt == DIV_CNT_MAX - 1'b1)
                n_state <= BIT1;
            else
                n_state <= BIT0;
        end
        BIT1:begin
            if(div_cnt == DIV_CNT_MAX - 1'b1)
                n_state <= BIT2;
            else
                n_state <= BIT1;
        end
        BIT2:begin
            if(div_cnt == DIV_CNT_MAX - 1'b1)
                n_state <= BIT3;
            else
                n_state <= BIT2;
        end
        BIT3:begin
            if(div_cnt == DIV_CNT_MAX - 1'b1)
                n_state <= BIT4;
            else
                n_state <= BIT3;
        end
        BIT4:begin
            if(div_cnt == DIV_CNT_MAX - 1'b1)
                n_state <= BIT5;
            else
                n_state <= BIT4;
        end
        BIT5:begin
            if(div_cnt == DIV_CNT_MAX - 1'b1)
                n_state <= BIT6;
            else
                n_state <= BIT5;
        end
        BIT6:begin
            if(div_cnt == DIV_CNT_MAX - 1'b1)
                n_state <= BIT7;
            else
                n_state <= BIT6;
        end
        BIT7:begin
            if(div_cnt == DIV_CNT_MAX - 1'b1 && ri_I_number == 'd0)
                n_state <= CSE_DELAY;
            else if(div_cnt == DIV_CNT_MAX - 1'b1 && ri_I_number != 'd0)
                n_state <= BIT0;
            else
                n_state <= BIT7;
        end
        CSE_DELAY:begin
            if(delay_cs_cnt == CS_DELAY - 1'b1)
                n_state <= DELAY;
            else
                n_state <= CSE_DELAY;
        end
        DELAY:begin
            if(busy_delay == ri_I_delay - 1'b1)
                n_state <= IDLE;
            else
                n_state <= DELAY;
        end


        default :n_state <= IDLE;
        endcase
end
//3.状态输出
always @(posedge sys_clk or negedge rst_n) begin
        if(!rst_n)begin
            en_posedge      <= 'd0;
            ri_I_wt_data    <= 'd0;  
            ri_I_delay      <= 'd0;  
            ri_I_number     <= 'd0;  
            ro_spi_busy     <= 'd0;
            ro_cs           <= 'd0;
            ro_mosi         <= 'd0;
            delay_cs_cnt    <= 'd0;
            ro_sck          <= 'd0;
            bit_cnt         <= 'd0;
            div_cnt         <= 'd0;
            temp_rd_data    <= 'd0;
            ro_data_wtrdy   <= 'd0;
            next_wt_data    <= 'd0;
            ro_rd_data      <= 'd0;
            ro_rx_done      <= 'd0;
            busy_delay      <= 'd0;
            ro_spi_done     <= 'd0;
        end
        else begin
                case(c_state)
                        IDLE:begin
                        //en_posedge
                            en_posedge      <= {en_posedge[1:0],I_spi_en_once};
                            ri_I_wt_data    <= 'd0;  
                            ri_I_delay      <= 'd0;  
                            ri_I_number     <= 'd0;  
                            ro_spi_busy     <= 'd0;
                            ro_cs           <= 'd0;
                            ro_mosi         <= 'd0;
                            delay_cs_cnt    <= 'd0;
                            ro_sck          <= 'd0;
                            bit_cnt         <= 'd0;
                            div_cnt         <= 'd0;
                            temp_rd_data    <= 'd0;
                            ro_data_wtrdy   <= 'd0;
                            next_wt_data    <= 'd0;
                            ro_rd_data      <= 'd0;
                            ro_rx_done      <= 'd0;
                            busy_delay      <= 'd0;
                            ro_spi_done     <= 'd0;
                        end

                        GET_INITDATA:begin
                            ro_mosi      <= 'd0;
                            ro_spi_busy  <= 'd1;
                            ri_I_wt_data <= I_wt_data;  
                            ri_I_delay   <= I_delay  ;  
                            ri_I_number  <= I_number ;  
                        end
                        CSF_DELAY_MSB:begin
                        //
                        //ro_cs
                            ro_cs <= 'd1;
                        //MSB
                            if(CPHA == 0)
                                ro_mosi <= ri_I_wt_data[7];//修改了一下
                            else 
                                ro_mosi <= 'd0;   

                        //delay_cs_cnt
                            if(delay_cs_cnt == CS_DELAY - 1'b1)
                                delay_cs_cnt <= 'd0;
                            else
                                delay_cs_cnt <= delay_cs_cnt + 1'b1;
                        end
                        BIT0:begin
                        //ro_rx_done
                        ro_rx_done <= 1'b0;
                        //div_cnt
                            if(div_cnt == DIV_CNT_MAX - 1'b1)
                                div_cnt <= 'd0;
                            else
                                div_cnt <= div_cnt + 1'b1;
                        //bit_cnt
                            if(div_cnt == DIV_CNT_MAX - 1'b1)
                                bit_cnt <= bit_cnt + 1'b1;
                            else
                                bit_cnt <= bit_cnt;
                        //ro_sck
                            if(div_cnt == DIV_CNT_MAX/2 - 1'b1)
                                ro_sck <= 'd1;
                            else if(div_cnt == DIV_CNT_MAX - 1'b1)
                                ro_sck <= 'd0;
                            else
                                ro_sck <= ro_sck;
                        //ro_mosi
                            if(CPHA == 0)begin
                                if(div_cnt == DIV_CNT_MAX - 1'b1)
                                    ro_mosi <= ri_I_wt_data[7-1-bit_cnt];
                                else
                                    ro_mosi <= ro_mosi;
                            end
                            else begin
                                if(div_cnt == DIV_CNT_MAX/2 - 1'b1)
                                    ro_mosi <= ri_I_wt_data[7-bit_cnt];
                                else
                                    ro_mosi <= ro_mosi;
                            end
                        //temp_rd_data
                            if(CPHA == 0)begin
                                if(div_cnt == DIV_CNT_MAX/2 - 1'b1)
                                    temp_rd_data[7-bit_cnt] <= wi_miso;
                                else
                                    temp_rd_data[7-bit_cnt] <= temp_rd_data[7-bit_cnt];
                            end
                            else begin
                                if(div_cnt == DIV_CNT_MAX - 1'b1)
                                    temp_rd_data[7-bit_cnt] <= wi_miso;
                                else
                                    temp_rd_data[7-bit_cnt] <= temp_rd_data[7-bit_cnt];
                            end
                        //ri_I_number
                            if(div_cnt == DIV_CNT_MAX - 1'b1)
                                ri_I_number <= ri_I_number - 1'b1;
                            else
                                ri_I_number <= ri_I_number;
                        //ro_data_wtrdy
                            if(div_cnt == DIV_CNT_MAX - 1'b1)
                                ro_data_wtrdy <= 1'b1;
                            else
                                ro_data_wtrdy <= 1'b0;
                        end
                        BIT1:begin
                        //ro_data_wtrdy
                        ro_data_wtrdy <= 1'b0;
                        //div_cnt
                            if(div_cnt == DIV_CNT_MAX - 1'b1)
                                div_cnt <= 'd0;
                            else
                                div_cnt <= div_cnt + 1'b1;
                        //bit_cnt
                            if(div_cnt == DIV_CNT_MAX - 1'b1)
                                bit_cnt <= bit_cnt + 1'b1;
                            else
                                bit_cnt <= bit_cnt;
                        //ro_sck
                            if(div_cnt == DIV_CNT_MAX/2 - 1'b1)
                                ro_sck <= 'd1;
                            else if(div_cnt == DIV_CNT_MAX - 1'b1)
                                ro_sck <= 'd0;
                            else
                                ro_sck <= ro_sck;
                        //ro_mosi
                            if(CPHA == 0)begin
                                if(div_cnt == DIV_CNT_MAX - 1'b1)
                                    ro_mosi <= ri_I_wt_data[7-1-bit_cnt];
                                else
                                    ro_mosi <= ro_mosi;
                            end
                            else begin
                                if(div_cnt == DIV_CNT_MAX/2 - 1'b1)
                                    ro_mosi <= ri_I_wt_data[7-bit_cnt];
                                else
                                    ro_mosi <= ro_mosi;
                            end
                        //temp_rd_data
                            if(CPHA == 0)begin
                                if(div_cnt == DIV_CNT_MAX/2 - 1'b1)
                                    temp_rd_data[7-bit_cnt] <= wi_miso;
                                else
                                    temp_rd_data[7-bit_cnt] <= temp_rd_data[7-bit_cnt];
                            end
                            else begin
                                if(div_cnt == DIV_CNT_MAX - 1'b1)
                                    temp_rd_data[7-bit_cnt] <= wi_miso;
                                else
                                    temp_rd_data[7-bit_cnt] <= temp_rd_data[7-bit_cnt];

                            end
                        //next_wt_data
                            if(div_cnt == DIV_CNT_MAX - 1'b1)
                                next_wt_data <= I_wt_data;
                            else
                                next_wt_data <= next_wt_data;
                        end
                        BIT2:begin
                        //div_cnt
                            if(div_cnt == DIV_CNT_MAX - 1'b1)
                                div_cnt <= 'd0;
                            else
                                div_cnt <= div_cnt + 1'b1;
                        //bit_cnt
                            if(div_cnt == DIV_CNT_MAX - 1'b1)
                                bit_cnt <= bit_cnt + 1'b1;
                            else
                                bit_cnt <= bit_cnt;
                        //ro_sck
                            if(div_cnt == DIV_CNT_MAX/2 - 1'b1)
                                ro_sck <= 'd1;
                            else if(div_cnt == DIV_CNT_MAX - 1'b1)
                                ro_sck <= 'd0;
                            else
                                ro_sck <= ro_sck;
                        //ro_mosi
                            if(CPHA == 0)begin
                                if(div_cnt == DIV_CNT_MAX - 1'b1)
                                    ro_mosi <= ri_I_wt_data[7-1-bit_cnt];
                                else
                                    ro_mosi <= ro_mosi;
                            end
                            else begin
                                if(div_cnt == DIV_CNT_MAX/2 - 1'b1)
                                    ro_mosi <= ri_I_wt_data[7-bit_cnt];
                                else
                                    ro_mosi <= ro_mosi;
                            end
                        //temp_rd_data
                            if(CPHA == 0)begin
                                if(div_cnt == DIV_CNT_MAX/2 - 1'b1)
                                    temp_rd_data[7-bit_cnt] <= wi_miso;
                                else
                                    temp_rd_data[7-bit_cnt] <= temp_rd_data[7-bit_cnt];
                            end
                            else begin
                                if(div_cnt == DIV_CNT_MAX - 1'b1)
                                    temp_rd_data[7-bit_cnt] <= wi_miso;
                                else
                                    temp_rd_data[7-bit_cnt] <= temp_rd_data[7-bit_cnt];

                            end
                        end
                        BIT3:begin
                        //div_cnt
                            if(div_cnt == DIV_CNT_MAX - 1'b1)
                                div_cnt <= 'd0;
                            else
                                div_cnt <= div_cnt + 1'b1;
                        //bit_cnt
                            if(div_cnt == DIV_CNT_MAX - 1'b1)
                                bit_cnt <= bit_cnt + 1'b1;
                            else
                                bit_cnt <= bit_cnt;
                        //ro_sck
                            if(div_cnt == DIV_CNT_MAX/2 - 1'b1)
                                ro_sck <= 'd1;
                            else if(div_cnt == DIV_CNT_MAX - 1'b1)
                                ro_sck <= 'd0;
                            else
                                ro_sck <= ro_sck;
                        //ro_mosi
                            if(CPHA == 0)begin
                                if(div_cnt == DIV_CNT_MAX - 1'b1)
                                    ro_mosi <= ri_I_wt_data[7-1-bit_cnt];
                                else
                                    ro_mosi <= ro_mosi;
                            end
                            else begin
                                if(div_cnt == DIV_CNT_MAX/2 - 1'b1)
                                    ro_mosi <= ri_I_wt_data[7-bit_cnt];
                                else
                                    ro_mosi <= ro_mosi;
                            end
                        //temp_rd_data
                            if(CPHA == 0)begin
                                if(div_cnt == DIV_CNT_MAX/2 - 1'b1)
                                    temp_rd_data[7-bit_cnt] <= wi_miso;
                                else
                                    temp_rd_data[7-bit_cnt] <= temp_rd_data[7-bit_cnt];
                            end
                            else begin
                                if(div_cnt == DIV_CNT_MAX - 1'b1)
                                    temp_rd_data[7-bit_cnt] <= wi_miso;
                                else
                                    temp_rd_data[7-bit_cnt] <= temp_rd_data[7-bit_cnt];

                            end
                        end
                        BIT4:begin
                        //div_cnt
                            if(div_cnt == DIV_CNT_MAX - 1'b1)
                                div_cnt <= 'd0;
                            else
                                div_cnt <= div_cnt + 1'b1;
                        //bit_cnt
                            if(div_cnt == DIV_CNT_MAX - 1'b1)
                                bit_cnt <= bit_cnt + 1'b1;
                            else
                                bit_cnt <= bit_cnt;
                        //ro_sck
                            if(div_cnt == DIV_CNT_MAX/2 - 1'b1)
                                ro_sck <= 'd1;
                            else if(div_cnt == DIV_CNT_MAX - 1'b1)
                                ro_sck <= 'd0;
                            else
                                ro_sck <= ro_sck;
                        //ro_mosi
                            if(CPHA == 0)begin
                                if(div_cnt == DIV_CNT_MAX - 1'b1)
                                    ro_mosi <= ri_I_wt_data[7-1-bit_cnt];
                                else
                                    ro_mosi <= ro_mosi;
                            end
                            else begin
                                if(div_cnt == DIV_CNT_MAX/2 - 1'b1)
                                    ro_mosi <= ri_I_wt_data[7-bit_cnt];
                                else
                                    ro_mosi <= ro_mosi;
                            end
                        //temp_rd_data
                            if(CPHA == 0)begin
                                if(div_cnt == DIV_CNT_MAX/2 - 1'b1)
                                    temp_rd_data[7-bit_cnt] <= wi_miso;
                                else
                                    temp_rd_data[7-bit_cnt] <= temp_rd_data[7-bit_cnt];
                            end
                            else begin
                                if(div_cnt == DIV_CNT_MAX - 1'b1)
                                    temp_rd_data[7-bit_cnt] <= wi_miso;
                                else
                                    temp_rd_data[7-bit_cnt] <= temp_rd_data[7-bit_cnt];

                            end
                        end
                        BIT5:begin
                        //div_cnt
                            if(div_cnt == DIV_CNT_MAX - 1'b1)
                                div_cnt <= 'd0;
                            else
                                div_cnt <= div_cnt + 1'b1;
                        //bit_cnt
                            if(div_cnt == DIV_CNT_MAX - 1'b1)
                                bit_cnt <= bit_cnt + 1'b1;
                            else
                                bit_cnt <= bit_cnt;
                        //ro_sck
                            if(div_cnt == DIV_CNT_MAX/2 - 1'b1)
                                ro_sck <= 'd1;
                            else if(div_cnt == DIV_CNT_MAX - 1'b1)
                                ro_sck <= 'd0;
                            else
                                ro_sck <= ro_sck;
                        //ro_mosi
                            if(CPHA == 0)begin
                                if(div_cnt == DIV_CNT_MAX - 1'b1)
                                    ro_mosi <= ri_I_wt_data[7-1-bit_cnt];
                                else
                                    ro_mosi <= ro_mosi;
                            end
                            else begin
                                if(div_cnt == DIV_CNT_MAX/2 - 1'b1)
                                    ro_mosi <= ri_I_wt_data[7-bit_cnt];
                                else
                                    ro_mosi <= ro_mosi;
                            end
                        //temp_rd_data
                            if(CPHA == 0)begin
                                if(div_cnt == DIV_CNT_MAX/2 - 1'b1)
                                    temp_rd_data[7-bit_cnt] <= wi_miso;
                                else
                                    temp_rd_data[7-bit_cnt] <= temp_rd_data[7-bit_cnt];
                            end
                            else begin
                                if(div_cnt == DIV_CNT_MAX - 1'b1)
                                    temp_rd_data[7-bit_cnt] <= wi_miso;
                                else
                                    temp_rd_data[7-bit_cnt] <= temp_rd_data[7-bit_cnt];

                            end
                        end
                        BIT6:begin
                        //div_cnt
                            if(div_cnt == DIV_CNT_MAX - 1'b1)
                                div_cnt <= 'd0;
                            else
                                div_cnt <= div_cnt + 1'b1;
                        //bit_cnt
                            if(div_cnt == DIV_CNT_MAX - 1'b1)
                                bit_cnt <= bit_cnt + 1'b1;
                            else
                                bit_cnt <= bit_cnt;
                        //ro_sck
                            if(div_cnt == DIV_CNT_MAX/2 - 1'b1)
                                ro_sck <= 'd1;
                            else if(div_cnt == DIV_CNT_MAX - 1'b1)
                                ro_sck <= 'd0;
                            else
                                ro_sck <= ro_sck;
                        //ro_mosi
                            if(CPHA == 0)begin
                                if(div_cnt == DIV_CNT_MAX - 1'b1)
                                    ro_mosi <= ri_I_wt_data[7-1-bit_cnt];
                                else
                                    ro_mosi <= ro_mosi;
                            end
                            else begin
                                if(div_cnt == DIV_CNT_MAX/2 - 1'b1)
                                    ro_mosi <= ri_I_wt_data[7-bit_cnt];
                                else
                                    ro_mosi <= ro_mosi;
                            end
                        //temp_rd_data
                            if(CPHA == 0)begin
                                if(div_cnt == DIV_CNT_MAX/2 - 1'b1)
                                    temp_rd_data[7-bit_cnt] <= wi_miso;
                                else
                                    temp_rd_data[7-bit_cnt] <= temp_rd_data[7-bit_cnt];
                            end
                            else begin
                                if(div_cnt == DIV_CNT_MAX - 1'b1)
                                    temp_rd_data[7-bit_cnt] <= wi_miso;
                                else
                                    temp_rd_data[7-bit_cnt] <= temp_rd_data[7-bit_cnt];

                            end
                        end
                        BIT7:begin
                        //div_cnt
                            if(div_cnt == DIV_CNT_MAX - 1'b1)
                                div_cnt <= 'd0;
                            else
                                div_cnt <= div_cnt + 1'b1;
                        //bit_cnt
                            if(div_cnt == DIV_CNT_MAX - 1'b1)
                                bit_cnt <= 'd0;
                            else
                                bit_cnt <= bit_cnt;
                        //ro_sck
                            if(div_cnt == DIV_CNT_MAX/2 - 1'b1)
                                ro_sck <= 'd1;
                            else if(div_cnt == DIV_CNT_MAX - 1'b1)
                                ro_sck <= 'd0;
                            else
                                ro_sck <= ro_sck;
                        //ro_mosi
                            if(CPHA == 0)begin
                                if(ri_I_number == 'd0)begin
                                    if(div_cnt == DIV_CNT_MAX - 1'b1)
                                        ro_mosi <= 1'b0;//默认状态
                                    else
                                        ro_mosi <= ro_mosi;
                                end
                                else begin
                                    if(div_cnt == DIV_CNT_MAX - 1'b1)
                                        ro_mosi <= next_wt_data[7];// NEXT OF MSB
                                    else
                                        ro_mosi <= ro_mosi;
                                end
                            end
                            else begin


                                if(div_cnt == DIV_CNT_MAX/2 - 1'b1)
                                    ro_mosi <= ri_I_wt_data[7-bit_cnt];
                                else
                                    ro_mosi <= ro_mosi;


                            end
                        //temp_rd_data
                            if(CPHA == 0)begin
                                if(div_cnt == DIV_CNT_MAX/2 - 1'b1)
                                    temp_rd_data[7-bit_cnt] <= wi_miso;
                                else
                                    temp_rd_data[7-bit_cnt] <= temp_rd_data[7-bit_cnt];
                            end
                            else begin
                                if(div_cnt == DIV_CNT_MAX - 1'b1)
                                    temp_rd_data[7-bit_cnt] <= wi_miso;
                                else
                                    temp_rd_data[7-bit_cnt] <= temp_rd_data[7-bit_cnt];

                            end
                        //next_wt_data要将数据再赋值给ri_I_wt_data
                            if(div_cnt == DIV_CNT_MAX - 1'b1)
                                ri_I_wt_data <= next_wt_data;
                            else
                                ri_I_wt_data <= ri_I_wt_data;
                        //ro_rd_data
                            if(CPHA == 0)begin
                                if(div_cnt == DIV_CNT_MAX/2 - 1'b1)
                                    ro_rd_data <= {temp_rd_data[7:1],wi_miso};
                                else
                                    ro_rd_data <= ro_rd_data;
                            end
                            else begin
                                if(div_cnt == DIV_CNT_MAX - 1'b1)
                                    ro_rd_data <= {temp_rd_data[7:1],wi_miso};
                                else
                                    ro_rd_data <= ro_rd_data;
                            end
                        //ro_rx_done
                            if(div_cnt == DIV_CNT_MAX - 1'b1)
                                ro_rx_done <= 1'b1;
                            else
                                ro_rx_done <= ro_rx_done;
                        end
                        CSE_DELAY:begin
                        //ro_rx_done
                        ro_rx_done <= 1'b0;
                        //delay_cs_cnt
                            if(delay_cs_cnt == CS_DELAY - 1'b1)
                                delay_cs_cnt <= 'd0;
                            else
                                delay_cs_cnt <= delay_cs_cnt + 1'b1;
                        //ro_cs
                            if(delay_cs_cnt == CS_DELAY - 1'b1)
                                ro_cs <= 'd0;
                            else
                                ro_cs <= ro_cs;
                        end
                        DELAY:begin
                        //busy_delay
                        if(busy_delay == ri_I_delay - 1'b1)
                            busy_delay <= 'd0;
                        else
                            busy_delay <= busy_delay + 1'b1;
                        //ro_busy  
                        if(busy_delay == ri_I_delay - 1'b1)
                            ro_spi_busy  <= 'd0;
                        else
                            ro_spi_busy <= ro_spi_busy;
                        //ro_spi_done
                        if(busy_delay == ri_I_delay - 1'b1)
                            ro_spi_done  <= 'd1;
                        else
                            ro_spi_done <= ro_spi_done;

                        end

                        default:begin
                            ro_mosi <= 1'b0;
                            ro_cs <= 1'b0;
                            ro_sck <= 1'b0;
                        end
                        endcase   
        end
        
end

//----------------------------------------------------------------------------  


endmodule