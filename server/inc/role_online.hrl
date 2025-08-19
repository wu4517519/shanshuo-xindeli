%%----------------------------------------------------
%% 角色在线相关数据结构定义
%% 
%% @author cayleung@gmail.com
%%----------------------------------------------------

%% 在线角色数据集合
-record(role_online, {
      id = {0, 0} %% 角色ID
    , pid        %% 角色进程pid
    , conn_pid   %% 连接id
    , name       %% 角色名称
    , account    %% 帐号名称
    , status     %% 状态
    , lev        %% 等级
    , sex        %% 性别
    , realm      %% 阵营
    , platform   %% 平台标志
    , channel    %% 渠道
    , career     %% 职业
    , power      %% 战力
    , face_id    %% 头像
    , face_file = <<>>       %% 头像文件
    , face_update_time = 0   %% 头像更新时间
    , socket     %% Socket
    , max_dun_id %% 最大剧情副本ID
    , province_name %% 省
    , city_name     %% 城市名
}
).
