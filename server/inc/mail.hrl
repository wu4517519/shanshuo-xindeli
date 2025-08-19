%%----------------------------------------------------
%% 邮件系统数据结构
%% 
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------

-define(mail_personal, 0).      %% 邮件类型: 私人邮件
-define(mail_system, 1).        %% 邮件类型: 系统邮件
-define(mail_feedback, 3).      %% 邮件类型：客服反馈（可评价）

-define(mail_unread, 0).        %% 邮件状态: 未读
-define(mail_read, 1).          %% 邮件状态: 已读
-define(mail_reward, 2).        %% 邮件状态: 已领

-define(mail_max_title_length, 40).    %% 邮件标题最大长度，系统邮件不受此限制
-define(mail_max_content_length, 120).  %% 邮件内容最大长度，系统邮件不受此限制

-define(mail_sess_id, sys_env:update_counter(mail_sess_id, 1)).  %% 获取邮件会话ID
-define(mail_timeout, ?day_s(7)).    %% 邮件过期时间
-define(mail_max_num, 100).      %% 邮箱最大容量

-define(feedback_undo, 0).   %% 反馈状态：未评价
-define(feedback_done, 1).   %% 反馈状态：已评价
-define(feedback_cancel, 2). %% 反馈状态：放弃评价
-define(feedback_ban, 3).    %% 反馈状态：不可评价

-define(feedback_state_0, 0).   %% 反馈状态：未处理
-define(feedback_state_1, 1).   %% 反馈状态：待回复
-define(feedback_state_2, 2).   %% 反馈状态：已回复
-define(feedback_state_3, 3).   %% 反馈状态：已完成待评价
-define(feedback_state_4, 4).   %% 反馈状态：已评价
-define(feedback_state_5, 5).   %% 反馈状态：超时

%% 每封邮件最大的附件数
-define(mail_max_item_num, 15).

-define(gmail_type_normal, 0).   %% 普通类型全服(有效时间内在线达成条件即可)
-define(gmail_type_online, 1).   %% 开始时在线

%% 邮件数据
-record(mail, {
        %% 邮件会话ID，{编号, 服务器ID}
        sess                        :: {pos_integer(), bitstring()}
        %% 邮件接收者
        ,to                         :: {pos_integer(), bitstring()}
        %% 邮件接收者名称
        ,to_name = <<>>             :: bitstring()
        %% 邮件发送者
        ,from                       :: {non_neg_integer(), bitstring()}
        %% 邮件发送者名称
        ,from_name = <<>>           :: bitstring()
        %% 邮件类型
        ,type = ?mail_system        :: 0..1
        %% 群发组号
        ,group_id = 0               :: non_neg_integer()
        %% 邮件状态
        ,status = ?mail_unread      :: 0..1
        %% 邮件标题
        ,subject = <<>>             :: bitstring()
        %% 邮件内容
        ,content = <<>>             :: bitstring()
        %% 资产列表
        ,assets = []                :: [tuple()]
        %% 邮件物品 #item{}(包括铜钱和其它一些数值类的奖励)
        ,items = []                 :: [tuple()]
        %% 邮件发出源头
        ,source = <<>>              :: pos_integer()
        %% 邮件收到
        ,rev_ts = 0                 :: pos_integer()
        %% 读取时间
        ,read_time = 0              :: pos_integer()
        %% 邮件发出时间
        ,send_time = 0              :: pos_integer()
        %% 超时时间
        ,time_out = 0               :: pos_integer()
        %% 能否手动删除
        ,can_del = 1                :: 0..1
    }
).

%% 全服邮件 只发一封 每人只能领取一次
-record(gmail, {
    id = 0          %% ID 全服邮件ID
    %% 类型
    ,type = 0                   :: non_neg_integer()
    %% 邮件类型
    ,mail_type = ?mail_system   :: non_neg_integer()
    %% 邮件标题
    ,subject = <<>>             :: bitstring()
    %% 邮件内容
    ,content = <<>>             :: bitstring()
    %% 资产列表
    ,assets = []                :: [tuple()]
    %% 邮件物品 #item{}(包括铜钱和其它一些数值类的奖励)
    ,items = []                 :: [tuple()]
    %% 开始时间
    ,start_time = 0             :: non_neg_integer()
    %% 结束时间
    ,end_time = 0               :: non_neg_integer()
    %% 规则要求
    ,conds = []                 :: list()
    %% 邮件发出源头
    ,source = <<>>              :: pos_integer()
    %% 能否手动删除
    ,can_del = 1                :: 0..1
}).

%% 反馈状态
-record(feedback, {
    sess              %% 邮件会话ID，{编号, 服务器ID}
    ,rid              %% 玩家ID
    ,feedback_id = 0  %% 后台回复Id
    ,status = ?feedback_undo  %% 状态
    ,score = 0        %% 评分
    ,send_time = 0    %% 发送时间
    ,time_out = 0     %% 过期时间
}).

%% 反馈详情
-record(role_feedback_info, {
    role_id                %% 角色id {rid,sid}
    ,id = 0  %% 反馈Id
    ,state = 0  %% 反馈状态(1:待回复 2:已回复 3:已完成待评价 4:已评价 5:已超时)
    ,status2 = 0        %% 最新回复查看状态(0:未读 1:已读)
    ,start_time = 0    %% 创建时间
    ,end_msg_time = 0    %% 最新消息时间
    ,finish_time = 0    %% 完成时间
    ,score_time = 0    %% 评分时间
    ,title = <<>>     %% 标题
    ,content = <<>>     %% 描述内容
    ,questions_lists = []   %% 问题详情
    ,answer_lists = []   %% 回复详情
    ,score = 0        %% 评分(0:未评分)
}).