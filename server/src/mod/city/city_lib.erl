%%----------------------------------------------------
%% 建筑通用模块
%%
%% @author liwenlong@shiyuegame.com
%%----------------------------------------------------
-module(city_lib).
-export([
    check_activate_cond/2
]).
-include("common.hrl").
-include("role.hrl").
-include("dungeon.hrl").

%% @doc 检查建筑激活条件
-spec check_activate_cond(#role{}, Conds :: list()) -> true | {false, binary()}.
check_activate_cond(_Role, []) ->
    true;
check_activate_cond(Role, [Cond | Rest]) ->
    case check_activate_cond(Role, Cond) of
        true ->
            check_activate_cond(Role, Rest);
        {false, Msg} ->
            {false, Msg}
    end;
check_activate_cond(Role, {dun, DunBid}) ->
    case dungeon:is_pass(Role, DunBid) of
        true -> true;
        false ->
            #dungeon_data{name = Name} = dungeon_data:get(DunBid),
            {false, util:fbin("请先通关剧情副本【~ts】", [Name])}
    end;
check_activate_cond(#role{lev = Lev}, {lev, LevCfg}) ->
    case Lev >= LevCfg of
        true -> true;
        false -> {false, ?T("等级不足")}
    end;
check_activate_cond(_Role, {open_day, OpenDay}) ->
    case date:open_srv_day() >= OpenDay of
        true -> true;
        false -> {false, util:fbin(?T("开服不足~w天"), [OpenDay])}
    end;
check_activate_cond(Role, Unknow) ->
    ?ERR("[~ts]未处理的建筑激活条件:~w", [Role#role.name, Unknow]),
    {false, ?T("未处理的建筑激活条件")}.
