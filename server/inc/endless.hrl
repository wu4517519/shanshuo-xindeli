%%----------------------------------------------------
%  无尽试炼
%% @author yzq <741287960@qq.com>
%%----------------------------------------------------

-define(M_ENDLESS_VER, 2).  %% 无尽试炼个人版本号
-define(NEW_ENDLESS_VER, 1).  %% 新无尽试炼类型版本号

-define(endless_backoff_num, endless_data:get_const(backoff_num)).           %% 重新挑战回退关卡
-define(endless_day_reward, endless_data:get_const(dayreward_roundnum)).     %% 每天首通奖励关卡数
-define(endless_max_round,   endless_data:get_const(max_roundnum)).          %% 老版无尽最大层数
-define(endless_new_max_round,   endless_data:get_const(new_max_roundnum)).  %% 新版无尽最大层数
-define(endless_appoint_max, 1).            %% 每天可派遣英雄数
-define(endless_hire_max,  1).              %% 可雇佣英雄数
-define(endless_hire_differ_lev,  10).      %% 可雇佣英雄等级差
-define(endless_hire_every_num, 5).         %% 每个英雄可被雇佣次数
-define(endless_select_buff_round, endless_data:get_const(buffchoice_interval)).      %% 多少回合选择BUFF
-define(endless_day_friend_num, endless_data:get_const(support_reward_limit)).        %% 每天前X次雇佣赠送友情点
-define(endless_send_friend_point, endless_data:get_const(support_reward)).           %% 每天雇佣赠送友情点

-define(endless_start_date, endless_data:get_const(endless_start_date)).           %% 无尽玩法开始的时间戳
-define(endless_new_limit, endless_data:get_const(endless_new_limit)).               %%参与新无尽所需老无尽关卡
-define(endless_new_limit_lev, endless_data:get_const(endless_new_limit_lev)).      %%参与新无尽所需等级
-define(endless_new_max_pass, endless_data:get_const(endless_new_max_pass)).        %%新无尽每日挑战关卡上限
%% 雇佣
-define(endless_employ_hire, 1).            %% 雇佣英雄
-define(endless_employ_cancle, 0).          %% 取消雇佣

%%类型
-define(endless_type_water, 1).        %% 水类型
-define(endless_type_fire, 2).         %% 火类型
-define(endless_type_wind, 3).         %% 风类型
-define(endless_type_light_dark, 4).   %% 光暗类型
-define(endless_type_old, 5).          %% 老版类型

%% 角色无尽信息
-record(m_endless, {
    %%版本号
    ver = ?M_ENDLESS_VER                    ::pos_integer()
    %% 当前所在关卡
    ,r_id = 0                               ::pos_integer()
    %% 老无尽最大通关关卡
    ,max_id = 0                             ::pos_integer()
    %% 老无尽首通奖励领取
    ,ext_reward = []                        ::list()
    %% 老无尽今日开始关卡
    ,day_begin = 1                          ::pos_integer()
    %% 老无尽今日已通关卡
    ,day_pass = 0                           ::pos_integer()
    %% 每日累计奖励
    ,day_reward = []                        ::list()
    %% 雇佣信息
    ,employ = []                            ::list()
    %% 派出信息
    ,appoint = []                           ::list()

    %% 今日选择类型 0表示没有选择
    ,type = 0                               ::pos_integer()
    %% 今日可选择的新无尽的类型 0表示没有
    ,select_type = 0                        ::pos_integer()
    %% 新无尽的信息 #new_endless{}
    ,new_endless_list = []                  ::list()
    %%额外参数
    ,ext = []                               ::list()
    %%版本转换标识
    ,flag = ?false                         ::pos_integer()
}).

%%无尽新类型
-record(new_endless, {
    %%版本号
    ver = ?NEW_ENDLESS_VER                  ::pos_integer()
    %%类型
    ,type = 0                               ::pos_integer()
    %% 最大通关关卡
    ,max_id = 0                             ::pos_integer()
    %% 首通奖励领取
    ,ext_reward = []                        ::list()
    %% 今日开始关卡
    ,day_begin = 1                          ::pos_integer()
    %% 今日已通关卡
    ,day_pass = 0                           ::pos_integer()
    %% 额外参数
    ,ext = []                               ::list()
}).


%% 无尽试炼 配置数据
-record(endless_data, {
    %%类型
    type = 0
    %%关卡
    ,id = 0
    %%名字
    ,name = <<>>
    %%等级
    ,lev = 0
    %%怪物列表
    ,unit_ids = []
    %%是否回血
    ,is_reset = 0
    %%阵法
    ,formation = undefined
}).

%% 伙伴支援
-record(endless_employ, {
    id = {{0,<<>>}, 0}    %% 伙伴雇佣 {角色ID,伙伴ID}
    ,rid = {0, <<>>}      %% 角色ID
    ,rname = <<>>         %% 角色名
    ,bid = 0              %% 伙伴ID
    ,plev = 0             %% 伙伴等级
    ,star = 0             %% 伙伴星级
    ,quality = 0          %% 伙伴品质
    ,break_lev = 0         %% 突破等级
    ,power = 0            %% 伙伴战力
    ,num = 0              %% 已被雇佣次数
    ,ext = []             %% 附加参数
}).

%% 支援机器人
-record(endless_robot_data, {
    id = 0                %% 机器人Id
    ,bid = 0              %% 英雄bid
    ,rname = <<>>         %% 好友名
    ,group_id = 0         %% 组Id
    ,unit_id = 0          %% 对应怪物Id
    ,lev = 0              %% 显示等级
    ,star = 0             %% 显示星级
    ,quality = 0          %% 显示品质
    ,power = 0            %% 显示战力
}).