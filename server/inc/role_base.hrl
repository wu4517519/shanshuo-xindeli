%%----------------------------------------------------
%% 角色基础数据结构定义
%%
%% @author cayleung@gmail.com
%%----------------------------------------------------

%% 基础角色数据集合（不涉及战斗和资产数据
-record(role_base, {
      id = {0, <<>>} %% 角色ID
    , pid        %% 角色进程pid
    , conn_pid   %% 连接进程pid
    , name       %% 角色名称
    , account    %% 帐号名称
    , lev = 1                %% 等级
    , sex = 0                %% 男女
    , career = 0             %% 职业
    , face_id = 0            %% 头像
    , face_file = <<>>       %% 头像文件
    , face_update_time = 0   %% 头像更新时间
    , power = 0              %% 战力
    , vip_lev = 0            %% VIP等级
}
).
