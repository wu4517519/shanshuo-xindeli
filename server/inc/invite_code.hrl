%%----------------------------------------------------
%% 邀请码
%% @author whjing2011@gmail.com
%%----------------------------------------------------

-define(M_INVITE_CODE, 1).          %% 版本号
-define(invite_code_bind_num, invite_code_data:get_const(bind_num)).  %% 绑定数量

%% 角色邀请码信息
-record(m_invite_code, {
    ver = ?M_INVITE_CODE
    ,bind_code = 0              %% 绑定邀请码
    ,bind_roleid = {0, <<>>}    %% 绑定角色
    ,reward_list = []           %% 奖励列表
}).

%% 角色邀请码信息
-record(invite_code_role, {
    role_id = {0, <<>>}   %% 角色ID
    ,code = 0             %% 邀请码
    ,time = 0             %% 时间
    ,num = 0              %% 邀请人数
    ,list = []            %% 绑定角色
    ,return_num = 0       %% 回归人数
    ,return_list = []     %% 绑定角色
}).

%% 角色绑定信息
-record(invite_code_bind, {
    role_id = {0, <<>>}   %% 角色ID
    ,bind_id = {0, <<>>}  %% 绑定ID
    ,account = <<>>       %% 账号
    ,name = <<>>          %% 角色名
    ,sex = 0              %% 性别
    ,lev = 0              %% 等级
    ,vip = 0              %% VIP等级
    ,power = 0            %% 战力
    ,face = 0             %% 头像
    ,avatar_bid = 0       %% 头像框
    ,online = 1           %% 是否在线
    ,login_time = 0       %% 登录时间
    ,code = 0             %% 邀请码
    ,time = 0             %% 时间
    ,reg_idfa = <<>>      %% 注册设备号
    ,reg_ip = <<>>        %% 注册IP
    ,is_return = 0        %% 是否回归
    ,return_charge = 0    %% 累计充值
    ,return_power = 0     %% 累计变化
    ,face_update_time = 0 %% 自定义头像更新时间
    ,face_file = <<>>     %% 自定义头像
}).
