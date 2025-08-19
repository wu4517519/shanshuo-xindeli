%%----------------------------------------------------
% 远征
%% @author yzq <741287960@qq.com>
%%----------------------------------------------------
-define(M_EXPEDITION_VER, 2).     %% 版本号

-define(expedition_type_guard, 1).   %% 守将关卡
-define(expedition_type_box, 2).    %% 宝箱关卡

-define(expedition_status_not_open, 0).  %% 未开启
-define(expedition_status_start, 1).     %% 可挑战
-define(expedition_status_finish, 2).    %% 已完成

-define(expedition_appoint_max, 1).            %% 每天可派遣英雄数
-define(expedition_max_floor, 15).             %% 远征最大关卡数（不包含宝箱）
-define(expedition_special_difficulty, 4).     %% 远征特殊难度（用于过渡到多难度版本时的兼容）

-record(m_expedition, {
    ver = ?M_EXPEDITION_VER
    ,guard_id = 0           %% 当前关卡
    ,partner_hp = []        %% 伙伴状态[{Id,HpPer}]
    ,list = []              %% 当前关卡信息
    ,employ = []            %% 雇佣信息
    ,appoint = []           %% 派出信息
    ,difficulty = 0         %% 难度
    ,max_difficulty = 0     %% 通关最大难度
    ,last_join_time = 0     %% 上次参与时间
    ,last_difficulty = {0, 0}  %% 昨天通关难度及关卡
    ,max_power = 0          %% 今天最大战力（用作匹配)
}).

%% 关卡数据
-record(expedition_f, {
    id = 1              :: 1..100     %% 关卡编号
    ,type = ?expedition_type_guard    %% 关卡类型
    ,robot_id = 0       %% 机器人ID >0 为机器人
    ,role_id = {0, <<>>}:: tuple()    %% 角色ID
    ,name = <<>>        :: bitstring()%% 角色名
    ,lev = 0            :: non_neg_integer() %% 角色等级
    ,face = 0           :: non_neg_integer() %% 头像ID
    ,power = 0          :: non_neg_integer() %% 关卡战力
    ,hallows_id = 0     :: non_neg_integer() %% 神器ID
    ,formation_type = 0 :: non_neg_integer() %% 阵容ID
    ,items = []         :: list()     %% 奖励信息
    ,guards = []        :: list()     %% 守卫信息
    ,partner_hp = []    :: list()     %% 血量
    ,status = 0         :: 0..2       %% 状态(0:未通关 1:可挑战 2:已挑战)
}).

%% 敌方伙伴信息
-record(expedition_f_pos, {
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
    ,attr_ratio = 1000  %% 属性比例
    ,ext = []           %% 附加参数
}).

%% 伙伴支援
-record(expedition_employ, {
    rid = {0, <<>>}      %% 角色ID
    ,rname = <<>>        %% 角色名
    ,num = 0             %% 今天共被租借次数
    ,list = []           %% 列表
}).

-record(expedition_employ_p, {
    id = 0                %% 伙伴ID
    ,bid = 0              %% 伙伴BID
    ,lev = 0              %% 伙伴等级
    ,star = 0             %% 伙伴星级
    ,quality = 0          %% 伙伴品质
    ,break_lev = 0        %% 突破等级
    ,power = 0            %% 伙伴战力
    ,num = 0              %% 已被雇佣次数
    ,ext = []             %% 附加参数
}).

%% 远征录像
-record(expedition_log, {
    id = {{0, <<>>}, 0}   %% {角色ID， 远征ID}
    ,list = []            %% 录像列表
}).

%% 录像基础数据信息
-record(expedition_replay, {
    id = 0                  %% 录像ID

    ,round = 0              %% 回合数
    ,ret = 0                %% 结果(0:平 1:A胜 2:B胜)
    ,time = 0               %% 时间
    ,difficulty = 0         %% 难度
    ,guard_id = 0           %% 当前关卡

    ,a_id = {0, <<>>}      %% A方信息
    ,a_name = <<>>          %%  进攻方名字
    ,a_lev = 0              %%  进攻方等级
    ,a_power = 0            %% A方战力
    ,a_formation_type = 0   %% A方阵法类型
    ,a_end_hp = 0           %% A队伍剩余血量百分比

    ,b_id = {0, <<>>}      %% B方信息
    ,b_name = <<>>          %% 防守方名字
    ,b_lev = 0              %% 防守方等级
    ,b_power = 0            %% B方战力
    ,b_formation_type = 0   %% B方阵法类型
    ,b_end_hp = 0           %% B队伍剩余血量百分比

    ,a_plist = []           %% A方伙伴
    ,b_plist = []           %% B方伙伴

    ,ext = []               %% 附加参数
}).

%% 录像伙伴数据信息
-record(expedition_replay_partner, {
    pos = 0         %% 位置
    ,bid = 0         %% BID
    ,lev = 0         %% 等级
    ,star = 0        %% 星级
    ,ext = []               %% 附加参数
}).