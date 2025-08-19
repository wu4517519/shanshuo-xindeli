%%----------------------------------------------------
%% 集群动态分组
%% @author whjing2011@gmail.com
%%----------------------------------------------------

%% 类型
-define(cluster_group_type_normal, 1).  %% 天梯

%% 所有类型信息
-define(cluster_group_type_list, [
    ?cluster_group_type_normal
]).

%% 分组方式
-define(cluster_group_mode_rand, 1).  %% 随机分组
-define(cluster_group_mode_order, 2). %% 顺库分组

%% 集群分组情况
-record(cluster_dynamic_group, {
    id = {1, <<>>}          %% {类型, 主服务器}
    ,min_world_lev = 0      %% 分组时世界等级下限值
    ,group_lev = 0          %% 分组等级
    ,mode = 1               %% 分组方式 
    ,list = []              %% 本组所有服信息
    ,srv_num = 0            %% 本组服数量
    ,time = 0               %% 分组时间
}).

%% 服务器信息
-record(cluster_dynamic_srv, {
    id = {1, <<>>}          %% {类型,服务器ID}
    ,name = <<>>            %% 服务器名称
    ,main_srv = <<>>        %% 主服务器ID
    ,list = []              %% 本组所有服务器信息
    ,mode = 1               %% 分组方式 
    ,group_lev = 0          %% 分组界等级
    ,init_world_lev = 0     %% 分组时世界等级
    ,world_lev = 0          %% 实时世界等级
    ,open_time = 0          %% 开服时间
    ,time = 0               %% 分组时间
}).

%% 本地小组信息
-record(cluster_dynamic_local_group, {
    type = 0        %% 类型
    ,main           %% 主服
    ,list = []      %% 所有服
}).
