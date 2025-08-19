%%----------------------------------------------------
% 勇者夺宝
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-define(m_holiday_snatch_ver, 1).     %% 版本号

%% 常量
-define(holiday_snatch_info_ext_role_buy_num, 1).   %% 玩家购买数据

%% 状态
-define(holiday_snatch_info_state_0, 0).            %% 待参与
-define(holiday_snatch_info_state_1, 1).            %% 待开奖
-define(holiday_snatch_info_state_2, 2).            %% 开奖展示
-define(holiday_snatch_info_state_3, 3).            %% 开奖展示(活动结束时才会有)
-define(holiday_snatch_info_state_4, 4).            %% 未达到最低开奖人数(活动结束时才会有)

%% 角色勇者夺宝信息
-record(m_holiday_snatch, {
    ver = ?m_holiday_snatch_ver
    ,camp_id = 0        %% 活动分组id
    ,buy_log = []       %% 各个奖池购买数据{{pos, round}, numlists}
    ,old_data = []      %% 上期活动
    ,ext = []           %% 额外参数
}).

%% 中央服勇者夺宝信息
-record(holiday_snatch, {
    zone_id = 0        %% 活动分组id
    ,info = []          %% 各个奖池数据
    ,ext = []           %% 额外参数
}).

%% @doc 奖池信息
-record(holiday_snatch_info, {
    pos = 0             %% 位置
    ,round = 1          %% 本位置当前开启次数
    ,id = 0             %% 当前奖池id
    ,num = 0            %% 当前购买人次
    ,num_list = []      %% 购买详情[{role_id, NumList}|_]
    ,win_num = 0        %% 中奖号码
    ,state = 0          %% 状态(0:待参与  1:待开奖  3:等待下一轮)
    ,state_time = 0     %% 状态结束时间戳
    ,rand_list = []     %% 剩余的号码（初始时产生足够的随机号码 购买时在这里随机数据）

    ,win_role_info = #{} %% 中奖玩家信息

    ,ext = []            %% 额外数据
}).

%% 游戏服统计信息
-record(holiday_snatch_role_info, {
    sid = <<>>          %% 服务器id
    ,num = 0            %% 人数
    ,open_srv_time = 0  %% 开服时间
    ,merge_srvs = []    %% 合在一起的服务器sid
    ,ext = []           %% 额外参数
}).

%% 日志
-record(holiday_snatch_log, {
    log_id = {0, 0}     %% 唯一id {pos, round}
    ,win_num = 0        %% 中奖号码
    ,win_role_info = #{}%% 中奖玩家信息
    ,join_num = 0       %% 参与人数
    ,max_num = 0        %% 参与最大人数
    ,time = 0           %% 开奖时间
    ,award = []         %% 奖励
    ,award_name = <<>>  %% 奖励名
    ,ext = []           %% 额外参数
}).
