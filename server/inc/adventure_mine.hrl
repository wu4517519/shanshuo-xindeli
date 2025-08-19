%%----------------------------------------------------
%  冒险矿战数据
%% @author yzq
%%----------------------------------------------------

%% 矿层数据
-record(adventure_mine_floor, {
    id = {0, 0}   %% {当前组，冒险层}
    ,list = []    %% 矿脉列表 [#adventure_mine_hole{}]
}).

%% 矿脉
-record(adventure_mine_hole, {
    room_id = 0           %% 所处的位置
    ,mine_id = 0       %% 矿脉类型
    ,role_id = {0, <<>>}   %% 当前占领的角色ID
    ,name = <<>>             %% 角色名
    ,lev = 0                 %% 角色等级
    ,face = 0                %% 头像ID
    ,last_fight = {0, <<>>}  %% 上一个挑战成功的角色ID
    ,occupy_time = 0         %% 占领的时间
    ,defense = []            %% 防守布阵
    ,hallows_id = 0          %% 圣器ID
    ,power = 0               %% 战力
    ,formation_type = 1      %% 阵法
    ,robot_id = 0            %% 机器人ID
    ,cool_time = 0           %% 冷却时间
    ,last_replay_id = 0      %% 录像ID
}).

%% 矿组挂机收益
-record(adventure_mine_group_hook, {
    group_id = 0    %% 组ID
    ,list = []      %% 每个矿的收益
}).

%% 矿组
-record(adventure_mine_hook, {
    id = {0, 0}              %% {层， 位置}
    ,role_id = {0, <<>>}     %% 占领玩家
    ,mine_id = 0             %% 层的类型
    ,plunder_count = 0       %% 已掠夺的次数
    ,last_hook_time = 0      %% 上次计算收益时间
    ,acc_hook_items = []     %% 当前累计奖励
    ,acc_hook_time = 0         %% 累计挂机时间
    ,occupy_time = 0         %% 占领的时间
    ,primary_count = 0       %% 初级旷工购买次数
    ,senior_count = 0        %% 高级旷工购买次数
    ,log = []                %% 用于记录矿的掠夺记录，有问题可以尝试复盘
}).

%% 布阵伙伴信息
-record(adventure_mine_pos, {
    pos = 0             %% 站位
    ,id = 0             %% 伙伴ID
    ,bid = 0            %% 伙伴BID
    ,lev = 0            %% 等级
    ,star = 0           %% 星级
    ,break_lev = 0      %% 突破等级
    ,power = 0          %% 战力
    ,use_skin = 0       %% 使用的皮肤
    ,set_skill = []     %% 天赋技能
    ,attr               %% 属性
    ,ext = []           %% 额外数据
}).

%% 挑战锁住
-record(adventure_mine_fight_lock, {
    id = {0, 0, 0}          %% {组，层，位置}
    ,is_fight = 0           %% 是否正在被挑战
    ,fight_rid = {0, <<>>}  %% 正在被角色挑战
    ,fight_pid = 0          %% 战斗PID(多场战斗的PID)
}).

%% 参加分组数据
-record(adventure_mine_role, {
    id = {0, <<>>}
    ,max_power = 0
    ,login_time = 0
    ,group_id = 0
}).

%% 分组数据
-record(adventure_mine_group, {
    group_id = 0
    ,num = 0    %% 当前分组的人数
    ,power = 0  %% 平均战力
    ,list = []  %% 参与的分组ID
}).

%% 角色日志
-record(adventure_mine_role_log, {
    id = {0, <<>>}          %% 角色ID
    ,logs = []              %% 日志列表
}).

%% 具体日志信息
-record(adventure_mine_log, {
    replay_id = 0             %%  录像ID
    ,floor = 0                %%  层数
    ,room_id = 0              %%  位置
    ,rid = {0, <<>>}          %%  对方角色ID
    ,name = <<>>              %%  对方名称
    ,lev = 0                  %%  对方等级
    ,mine_id = 0              %%  矿脉类型
    ,face = 0                 %%  对方头像
    ,avatar_id = 0            %%  对方头像框
    ,power = 0                %%  对方战力
    ,type = 1                 %%  类型 1:进攻 2:防守
    ,ret = 1                  %%  结果 1:胜利 2:被掠夺 3:被占领
    ,loss = []                %%  失去物品
    ,time = 0                 %%  时间
    ,expire = 0               %%  过期时间
}).

%% 占领过的数据
-record(adventure_mine_owned, {
    id = {0, <<>>}  %% 角色ID
    ,list = []      %% 占领列表
}).

%% 这个数据仅作展示用
-record(adventure_mine_owned_data, {
    id = {0, 0}  %% {层数，位置}
    ,pos = []    %% 布阵的阵容ID
}).