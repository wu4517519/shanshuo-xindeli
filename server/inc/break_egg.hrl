%%----------------------------------------------------
%  砸蛋
%% @author yzq <741287960@qq.com>
%%----------------------------------------------------

-define(M_BREAK_EGG_VER, 1).  %% 副本基础数据版本号

-define(egg_refresh_num, break_egg_data:get_const(egg_num)).   %% 每次刷新蛋的数量
-define(egg_break_free_num, break_egg_data:get_const(free_time)).  %% 每天免费次数
-define(egg_refresh_add_lucky, break_egg_data:get_const(add_lucky)). %% 每次砸蛋刷新增加的幸运值
-define(egg_max_log, break_egg_data:get_const(record_len)).      %% 砸蛋最大日志

-define(egg_type_ordinary, 1).  %% 普通蛋类型
-define(egg_type_perfect, 2).   %% 极品蛋类型

%% 角色无尽信息
-record(m_break_egg, {
    ver = ?M_BREAK_EGG_VER
    ,camp_id = 0    %% 当前活动ID
    ,lucky = 0      %% 幸运值
    ,refresh_time = 0  %%　刷新次数
    ,break_time = 0    %% 砸蛋次数
    ,egg_type = []     %% 每个蛋的类型
    ,last_list = []         %% 上次中奖数据
    ,each_list = []   %% 每种已砸中次数
    ,logs = []         %% 个人日志
}).

%% 支援机器人
-record(break_egg_data, {
    id = 0                %% 奖励ID
    ,rewards = []         %% 奖励列表
    ,rate = 0             %% 刷新概率
    ,lev_min = 0          %% 个人等级
    ,lev_max = 0          %% 个人等级
    ,time_min = 0         %% 砸蛋次数下限
    ,time_max = 0         %% 砸蛋次数上限
    ,is_record = 0        %% 是否记录
    ,is_notice = 0        %% 是否传闻
    ,is_effect = 0        %% 是否特效
    ,role_max = 0         %% 个人上限
    ,srv_max = 0          %% 总上限
    ,hit_must_not_after_m_times = 0          %% 抽中后M次不出
    ,not_hit_must_after_n_times = 0          %% N次不出必出
}).