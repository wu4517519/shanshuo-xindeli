%%----------------------------------------------------
%% 损益处理相关数据结构定义
%% @author yeahoo2000@gmail.com
%%----------------------------------------------------

%% 操作失败原因 (reason) 可用字段
%% 错误的道具：error_item
%% 背包已满：bag_full

-define(gain_max_int, 2100000000).              % 定义21亿为最大整数

-define(partner_gain_id,9999).                  % 表示掉落的是伙伴

%% 损益提示类型
-define(gain_notice_text, 1).                   % 纯文本
-define(gain_notice_show, 2).                   % 界面展示

%% 通用获得图标飞向
-define(gain_move_to_no, 0).        %% 不作飞向处理
-define(gain_move_to_adv_bag, 1).   %% 飞向冒险背包
-define(gain_move_to_bag, 2).       %% 飞向角色背包

%% 增加/获得
-record(gain, {
        %% 标签
        label           :: atom()
        %% 值，格式由具体的处理函数定义
        ,val            :: term()
        %% 操作失败时的提示信息
        ,msg = <<>>     :: bitstring()
        %% 来源标志
        ,flag           :: atom()
        %% 操作失败原因
        ,reason         :: atom()
        %% 附加信息(如掉落中标志是哪个NPC掉的，日志系统使用)
        ,ext = 0        :: term()
        %% 是否公告(方便掉落公告)
        ,notice = 0     :: 0..1
        %% 图标飞向
        ,move_to = 0    :: non_neg_integer()
    }
).

%% 减少/扣除
-record(loss, {
        %% 标签
        label           :: atom()
        %% 值，格式由具体的处理函数定义
        ,val            :: term()
        %% 拥有值
        ,own_val = 0    :: term()
        %% 操作失败时的提示信息
        ,msg = <<>>     :: bitstring()
        %% 来源标志
        ,flag           :: atom()
        %% 操作失败原因
        ,reason         :: atom()
        %% 附加信息
        ,ext = 0        :: term()
    }
).

%% 损益操作参数
-record(gain_loss_opts, {
          %% 损益提示标题
          title = <<>>,
          %% 损益操作成功后，返回操作成功的损益数据
          return_gl = [],
          is_continue = false,    %% 遇到false 是否继续
          %% gain、loss提示的优先顺序
          order = loss                          :: gain | loss,
          %% 获得提示标签
          gain_tag = <<>>                       :: binary(),
          %% 扣除提示标签
          loss_tag = <<>>                       :: binary(),
          %% 损益数据格式分隔符
          split_str = <<"，"/utf8>>             :: binary(),
          %% 获得、扣除操作分隔符
          split_op_str = <<"，"/utf8>>          :: binary(),
          %% 提示类型
          type = ?gain_notice_show              :: non_neg_integer(),
          %% 是否自己购买
          is_auto_buy = 0                       :: 0..1,
          %% 需要通知道具失败
          need_notify_fail_item = false         :: true | false,
          %% 日志名
          log_name = <<"市场"/utf8>>         :: true | false
         }
       ).

