%% 集群相关
-define(LINK_CENTER_NOTE_INTERVAL, ?minu_s(1)).   %% 单位秒
-define(PING_INTERVAL, ?minu_s(3)).   %% 单位秒

-define(cluster_type_group_guild_war, guild_war).    %% 联盟战
-define(cluster_type_group_rank_match, rank_match).  %% 段位赛
-define(cluster_type_group_cross_map, cross_map).    %% 跨服地图

-record(srv, {
      id = <<>>           %% 服务器唯一id
    , full_id = []       %% 服务器唯一id（全称
    , pid
    , type = normal      %% 服务器类型
    , platform           %% 平台名
    , name = <<>>        %% 游戏小名
    , node               %% 节点名
    , cookie
    , ver                %% 版本

      %% 是否为组内主服务器
    ,is_main = ?false
      %% 组号 (0代表不参与任何组)
    ,group_id = 0
}
).

-record(cloud_task, {
      id                  %% 模块唯一标识
    , pos = 0            %% 下标
}
).
%% 跨服组信息
-record(cross_group, {
    %% 所在组
    group_id = 0
     %% 主服务器节点
    ,main        %% #srv{}
     %% 组内服务器节点
    ,group_list = []    %% [#srv{}]
}
).
