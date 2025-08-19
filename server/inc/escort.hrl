%%% @author 刘锋林
%%% @doc  星宫头文件
%%%
%%% @end
%%%-------------------------------------------------------------------

-define(m_escort_ver, 1).                               %% 角色星命数据版本号

%% 常量
-define(escort_status_none, 0).                         %% 护送状态-未开始
-define(escort_status_join, 1).                         %% 护送状态-进行中

-define(escort_ref_type_1, 1).                          %% 品质刷新类型-普通
-define(escort_ref_type_2, 2).                          %% 品质刷新类型-一键刷橙

-define(escort_max_count, escort_data:const(escort_time)).                      %% 每日护送次数上限
-define(escort_max_plunder_time, escort_data:const(plunder_time)).              %% 每日掠夺次数上限
-define(escort_max_revenge_time, escort_data:const(revenge_time)).              %% 每日复仇次数上限
-define(escort_max_request_time, escort_data:const(request_time)).              %% 每日求助次数上限
-define(escort_max_help_time, escort_data:const(help_time)).                    %% 每日帮助次数上限
-define(escort_max_single_revenge_limit, escort_data:const(single_revenge_limit)).  %% 单次掠夺可复仇次数上限
-define(escort_max_mon_plunder_limit, escort_data:const(mon_plunder_limit)).   %% 每个雇佣兽被掠夺次数上限
-define(escort_max_plunder_num, escort_data:const(escortput_limit)).            %% 推送可掠夺上限
-define(escort_max_log_num, escort_data:const(plunder_log_limit)).              %% 掠夺日志记录上限
-define(escort_max_log_num2, escort_data:const(beplunder_log_limit)).            %% 掠夺日志记录上限

-define(escort_five_data_escort_count, 1).                                  %% 已派遣次数
-define(escort_five_data_plunder_count, 2).                                 %% 已掠夺次数
-define(escort_five_data_revenge_time, 3).                                  %% 已复仇次数
-define(escort_five_data_request_time, 4).                                  %% 已求助次数
-define(escort_five_data_help_time, 5).                                     %% 已帮助次数
-define(escort_five_data_ref_count, 6).                                     %% 刷新次数

%% 玩家数据
-record(m_escort, {
    ver = ?m_escort_ver             :: non_neg_integer()                      %% 版本号
    ,status = 0                     :: non_neg_integer()                      %% 护送状态
    ,quality = 0                    :: non_neg_integer()                      %% 品质
    ,end_time = 0                   :: non_neg_integer()                      %% 护送结束时间戳
    ,five_data = []                 :: list()                                 %% 5点重置数据
}).

%% 玩家数据
-record(escort, {
    id = {0, <<>>}            :: tuple()                                %% 角色id
    ,name = <<>>              ::  non_neg_integer()                     %% 名字
    ,gid = {0, <<>>}          :: tuple()                                %% 联盟id
    ,quality = 0              ::  non_neg_integer()                     %% 品质
    ,end_time = 0             ::  non_neg_integer()                     %% 护送结束时间戳
    ,plunder_lists = []       ::  non_neg_integer()                     %% 掠夺成功玩家id
    ,combat_lists = []        ::  non_neg_integer()                     %% 正在掠夺玩家
    ,gname = <<>>             ::  non_neg_integer()                     %% 联盟名
    ,power = 0                ::  non_neg_integer()                     %% 战力
}).

%% 掠夺玩家日志
-record(escort_plunder_role, {
    id = {0, <<>>}      %% 角色ID
    ,atk_logs = []      %% 掠夺日志
    ,def_logs = []      %% 被掠夺日志
}).

%% 掠夺日志
-record(escort_plunder_log, {
    id = 0              %% 日志id
    ,quality = 0        %% 护送品质
    ,rid = {0, <<>>}    %% 对方ID
    ,name = <<>>        %% 名称
    ,guild_name = <<>>  %% 名称
    ,face = 0           %% 对方头像
    ,lev = 0            %% 对方等级
    ,sex = 0            %% 性别
    ,power = 0          %% 战力
    ,avatar_id = 0      %% 头像框
    ,ret = 0            %% 结果(1:胜利 2:失败)
    ,atk_ret = 0        %% 反击结果（0:反击没出结果可继续反击/求助 1:成功   2:失败）
    ,items = []         %% 掠夺道具信息
    ,time = 0           %% 时间
    ,atk_count = 0      %% 已反击次数
    ,help_count = 0     %% 求助次数
    ,help_time = 0      %% 求助cd时间戳
    ,formation_type = 0 %% 阵法类型
    ,formation_lev = 0  %% 阵法等级
    ,pos_info = []      %% 对方上阵伙伴
    ,combat_role = []   %% 当前正在帮助玩家
    ,replay_id = 0      %% 录像id
    ,ext = []           %% 额外信息
}).

%% 日志伙伴信息
-record(escort_pos_info, {
    pos = 0             %% 站位
    ,id = 0             %% 伙伴ID
    ,bid = 0            %% 伙伴BID
    ,lev = 0            %% 等级
    ,quality = 0        %% 品质
    ,star = 0           %% 星级
    ,break_lev = 0      %% 突破等级
    ,power = 0          %% 战力
    ,speed = 0          %% 速度
    ,atk = 0            %% 攻击
    ,def = 0            %% 防御
    ,hp = 0             %% 气血
}).