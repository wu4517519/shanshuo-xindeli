%%----------------------------------------------------
%  最强仙尊-神殿
%% @author whjing2011@gmail.com
%%----------------------------------------------------

%% 最强仙尊 位置信息
-record(primus, {
    pos = 1             :: non_neg_integer()   %% 位置
    ,num = 0            :: non_neg_integer()   %% 进化次数
    ,status = 0         :: non_neg_integer()   %% 状态
    ,look_id = 0        :: non_neg_integer()   %% 外观
    ,role_id = {0, <<>>}:: tuple()            %% 角色ID
    ,name = <<>>        :: binary()            %% 角色名称
    ,lev = 0            :: non_neg_integer()   %% 角色等级
    ,face_id = 0        :: non_neg_integer()   %% 角色头像
    ,power = 0          :: non_neg_integer()   %% 角色战力
    ,face_update_time = 0 %% 自定义头像更新时间
    ,face_file = <<>>     %% 自定义头像
}).

%% 最强仙尊日志
-record(primus_log, {
    role_id = {0, <<>>} :: tuple()     %% 角色id
    ,name = <<>>        :: binary()            %% 角色名称
    ,lev = 0            :: non_neg_integer()   %% 角色等级
    ,face_id            :: non_neg_integer()   %% 角色头像
    ,power = 0          :: non_neg_integer()   %% 角色战力
    ,num = 0            :: non_neg_integer()   %% 进化次数
    ,replay_id = 0      :: non_neg_integer()   %% 录像ID
    ,formation_type = 0 :: non_neg_integer()   %% 阵法类型
    ,formation_lev = 0  :: non_neg_integer()   %% 阵法等级
    ,partner_list = []  :: list()              %% 伙伴列表
    ,time = 0           :: non_neg_integer()   %% 时间
    ,ret = 1            :: non_neg_integer()   %% 战场结果
    ,face_update_time = 0 %% 自定义头像更新时间
    ,face_file = <<>>     %% 自定义头像
}).
