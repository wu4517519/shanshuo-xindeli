%%----------------------------------------------------
%% 位置信息数据结构定义
%% 
%% @author cayleung@gmail.com
%%----------------------------------------------------

%% 首次进入时的默认位置
-define(POS_DEFAULT_LIST, [
    {80001, 5028, 3142}
]).
-define(POS_DEFAULT, util:rand_list(?POS_DEFAULT_LIST)).
%% 主城默认进入点
-define(POS_MAIN_CITY_LIST, [
        {10001, 1308,2022}
    ]
).
-define(POS_MAIN_CITY, util:rand_list(?POS_MAIN_CITY_LIST)).

%% 坐标版本号
-define(POS_VER, 2).

%% 位置信息历史记录
-record(pos_history, {
        %% 地图ID
        map_id = 0          :: non_neg_integer()
        %% 地图BID
        ,map_bid = 0        :: non_neg_integer()
        %% 服务器标识
        ,srv_id = <<>>      :: bitstring()
        %% x坐标
        ,x = 0              :: non_neg_integer()
        %% y坐标
        ,y = 0              :: non_neg_integer()
    }
).

%% 坐标数据结构
-record(pos, {
     ver = ?POS_VER
     %% 服务器标识
    ,srv_id = <<>>      :: bitstring()
    ,map_id = {0, <<>>} %% 当前所在地图id{MapBid, SrvId}
    ,map_pid = 0        %% 当前地图PID
    ,map_bid = 0        %% 所在地图的base_bid(冗余数据
    ,map_grid_pid = 0
    ,last               %% 上一个场景，无论上一场景是否复制场景（场景可能不存在
    ,hidden = 0         %% 是否隐藏状态(0:显示 1:隐藏)
    ,x = 0              %% 当前x坐标
    ,y = 0              %% 当前y坐标
    ,dir = 5            %% 角色面对的方向
}
).
