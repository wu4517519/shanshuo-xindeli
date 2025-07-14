%%----------------------------------------------------
%% 地图辅助工具
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(map_lib).
-export([
        role_online/1
        ,grid_mod/1
        ,get_type/1
    ]).
-include("common.hrl").
-include("role.hrl").
-include("map.hrl").
-include("pos.hrl").

%% 根据bid获取格子处理模块
-spec grid_mod(pos_integer()) -> atom().
grid_mod(Bid) ->
    case map_data:get(Bid) of 
        #map_data{is_single = ?true} -> map_single;
        _ -> map_grid
    end.

%% 获取地图类型
-spec get_type(pos_integer()) -> non_neg_integer().
get_type(Bid) ->
    case map_data:get(Bid) of 
        #map_data{type = Type} -> Type;
        _ -> 0
    end.

%% 角色登录进入地图
role_online(Role = #role{pos = undefined}) -> %% 第一次进入地图
    {ok, Role};
role_online(Role = #role{pos = #pos{srv_id = SrvId, map_id = MapId, x = X, y = Y}}) ->
    case map:role_enter({SrvId, MapId, X, Y}, Role) of 
        {ok, NRole} -> {ok, NRole};
        _ -> {ok, Role#role{pos = undefined}}
    end.
