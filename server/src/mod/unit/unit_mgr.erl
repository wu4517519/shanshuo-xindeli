%%----------------------------------------------------
%% 单位管理
%%
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(unit_mgr).
-behaviour(gen_server).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-export([
        start_link/0
        ,fetch_ids/1
        ,create_list/1
        ,create/2
        ,create/3
        ,create/4
        ,info/1
        ,info/2
        ,list_map/1
        ,list_battle/1
        ,list/2
        ,list/3
        ,map_type/2
        ,list_type/1
        ,remove_map_all/1
        ,remove_map_type/2
        ,remove/1
        ,sync_remove/1
        ,check_distance/4
        ,baseid_list/1
    ]
).
-include("common.hrl").
-include("unit.hrl").
-include("pos.hrl").
-include("role.hrl").
-include("map.hrl").
-include("guild.hrl").
-include("attr.hrl").

-record(state, {
        next_id = 100000
    }).

%% ----------------------------------------------------
%% 外部接口
%% ----------------------------------------------------

%% @doc 启动
-spec start_link() -> {ok, pid()} | ignore | {error, term()}.
start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

%% 删除指定地图上所有单位
-spec remove_map_all(MapId::pos_integer()) -> ok.
remove_map_all(MapId) ->
    UnitL = list_map(MapId),
    remove(UnitL).

%% 删除指定地图上所有指定类型单位
-spec remove_map_type(MapId::pos_integer(), Type::non_neg_integer()) -> ok.
remove_map_type(MapId, Type) ->
    UnitL = map_type(MapId, Type),
    remove(UnitL).

%% @doc 根据指定的单位ID删除地图单位
-spec remove(Unit::tuple() | #unit{} | [tuple() | #unit{}]) -> ok.
remove([]) ->
    ok;
remove([I | T]) ->
    remove(I),
    remove(T);
remove(#unit{pid = Pid}) when is_pid(Pid) ->
    unit:stop(Pid),
    ok;
remove(#unit{id = UnitId, pos = #pos{map_pid = MapPid}}) ->
    %% 非活动单位
    map:unit_leave(MapPid, UnitId),
    catch ets:delete(unit_info, UnitId),
    ok;
remove(UnitId) ->
    case info(UnitId) of
        {ok, #unit{pid = Pid}} when is_pid(Pid) ->
            %% 活动单位，结束进程
            unit:stop(Pid);
        {ok, #unit{pos = #pos{map_pid = MapPid}}} ->
            %% 非活动单位
            map:unit_leave(MapPid, UnitId),
            catch ets:delete(unit_info, UnitId);
        {error, not_found} ->
            skip;
        _E ->
            ?ERR("无法删除的地图单位：~w ~w ~w", [UnitId, _E, util:get_stacktrace()])
    end,
    ok.

%% @doc 根据指定的单位ID同步删除地图单位
-spec sync_remove(Unit::tuple() | #unit{}) -> ok | {error, any()}.
sync_remove(#unit{pid = Pid}) when is_pid(Pid) ->
    unit:sync_stop(Pid);
sync_remove(#unit{id = UnitId, pos = #pos{map_pid = MapPid}}) ->
    %% 非活动单位
    map:unit_leave(MapPid, UnitId),
    catch ets:delete(unit_info, UnitId),
    ok;
sync_remove(UnitId) ->
    case info(UnitId) of
        {ok, #unit{pid = Pid}} when is_pid(Pid) ->
            %% 活动单位，结束进程
            unit:sync_stop(Pid);
        {ok, #unit{pos = #pos{map_pid = MapPid}}} ->
            %% 非活动单位
            map:unit_leave(MapPid, UnitId),
            catch ets:delete(unit_info, UnitId),
            ok;
        _E ->
            ?ERR("无法删除的地图单位：~w", [_E]),
            {error, null_unit}
    end.

%% @doc 从本服的单位管理器获取多个新单位的ID
-spec fetch_ids(pos_integer()) -> {ok, list()} | {error, term()}.
fetch_ids(Num) ->
    ?CALL(?MODULE, {fetch_ids, Num}).

%% @doc 创建一批单位
-spec create_list([tuple()]) -> [#unit{}].
create_list(List) ->
    do_create_list(List, []).
do_create_list([], L) ->
    L;
do_create_list([{BattleId, CreateUnitId, {MapId, X, Y}, Args} | T], L) ->
    case unit_mgr:create(BattleId, CreateUnitId, {MapId, X, Y}, Args) of
        {ok, Unit} ->
            do_create_list(T, [Unit | L]);
        _Err ->
            do_create_list(T, L)
    end.

%% @doc 创建单位
-spec create(UnitId::pos_integer() | unit_id(), Base::pos_integer() | #unit_data{}, Pos::{pos_integer(), pos_integer(), pos_integer()}) -> {ok, #unit{}} | {error, term()}.
create(UnitId, Base, Pos) ->
    create(UnitId, Base, Pos, #{}).
%% @doc 创建单位
-spec create(UnitId::pos_integer() | unit_id(), Base::pos_integer() | #unit_data{}, Pos::{pos_integer(), pos_integer(), pos_integer()}, Args::#{}) -> {ok, #unit{}} | {error, term()}.
create({BattleId, Id}, UnitBase = #unit_data{activity = ?false}, Pos, Args) ->
    {ok, Unit} = unit_convert:to({unit, Pos, Args}, UnitBase),
    create({BattleId, Id}, Unit);
create(BattleId, UnitBase = #unit_data{}, Pos, Args) ->
    case fetch_ids(1) of
        {error, Reason} -> {error, Reason};
        {ok, [Id]} ->
            {ok, Unit} = unit_convert:to({unit, Pos, Args}, UnitBase),
            create({BattleId, Id}, Unit)
    end;
create(Id, BaseId, Pos, Args) ->
    case unit_data:get(BaseId) of
        undefined -> {error, unit_data_not_exists};
        UnitBase = #unit_data{} ->
            create(Id, UnitBase, Pos, Args)
    end.

%% @doc 非活动单位创建
create(Id, Unit = #unit{activity = ?true}) ->
    unit:create(Id, Unit#unit{id = Id});
create(Id, Unit = #unit{base_id = _BaseId, pos = Pos = #pos{map_id = MapId}}) ->
    U = Unit#unit{id = Id},
    {ok, MapUnit} = unit_convert:to(map_unit, U),
    case map:unit_enter(MapId, MapUnit) of
        error ->
            ?ERR("单位[~w]进入地图[~w]失败", [_BaseId, MapId]),
            {error, enter_map_failed};
        {ok, MapBaseId, MapPid, GridPid} ->
            NewU = U#unit{pos = Pos#pos{map_bid = MapBaseId, map_pid = MapPid, map_grid_pid = GridPid, srv_id = sys_env:get(server_id)}},
            catch ets:insert(unit_info, NewU),
            {ok, NewU}
    end.

%% @doc 查询当前节点单位信息
-spec info(UnitId) -> {ok, #unit{}} | {error, not_found} when
    UnitId :: {pos_integer(), pos_integer()} | pos_integer().
info(UnitId) ->
    case catch ets:lookup(unit_info, UnitId) of
        [U] -> {ok, U};
        _ -> {error, not_found}
    end.

%% @doc 跨节点查询单位信息
-spec info(bitstring(), UnitId) -> {ok, #unit{}} | {error, term()} when
    UnitId :: {pos_integer(), pos_integer()} | pos_integer().
info(SrvId, UnitId) ->
    cluster_lib:call(SrvId, unit_mgr, info, [UnitId]).

%% @doc 查找指定战场上所有单位
-spec list_battle(BattleId::non_neg_integer()) -> [#unit{}].
list_battle(BattleId) ->
    case catch ets:match_object(unit_info, #unit{id = {BattleId,'_'}, _ = '_'}) of
        L = [_ | _] -> L;
        _Err -> 
            [] 
    end.

%% @doc 查找指定地图上所有单位
-spec list_map(MapId::non_neg_integer()) -> [#unit{}].
list_map(MapId) ->
    case catch ets:match_object(unit_info, #unit{pos = #pos{map_id = MapId, _ = '_'}, _ = '_'}) of
        L = [_ | _] -> L;
        _Err -> 
            [] 
    end.

%% @doc 查找指定基础ID所有单位
-spec baseid_list(BaseId::non_neg_integer()) -> [#unit{}].
baseid_list(BaseId) ->
    case catch ets:match_object(unit_info, #unit{base_id = BaseId, _ = '_'}) of
        L = [_ | _] -> L;
        _Err -> 
            [] 
    end.

%% @doc 查找指定地图上固定单位
-spec list(MapId::non_neg_integer(), UnitBaseId::non_neg_integer()) -> [#unit{}].
list(MapId, UnitBaseId) ->
    case catch ets:match_object(unit_info, #unit{base_id = UnitBaseId, pos = #pos{map_id = MapId, _ = '_'}, _ = '_'}) of
        L = [_ | _] -> L;
        _Err -> 
            [] 
    end.

%% @doc 查找指定地图上区间范围的单位
list(MapId, MinBaseId, MaxBaseId) ->
    Ms = [{
            #unit{base_id = '$1', pos = #pos{map_id = '$2', _ = '_'}, _ = '_'},
            [{'andalso', {'>=', '$1', MinBaseId}, {'=<', '$1', MaxBaseId}, {'=:=', '$2', MapId}}],
            ['$_']
        }],
    case catch ets:select(unit_info, Ms) of
        L when is_list(L) -> L;
        _ -> []
    end.

%% @doc 获取指定地图指定类型的单位
-spec map_type(MapId::non_neg_integer(), Type::non_neg_integer()) -> [#unit{}].
map_type(MapId, Type) ->
     case catch ets:match_object(unit_info, #unit{type = Type, pos = #pos{map_id = MapId, _ = '_'}, _ = '_'}) of
        L = [_ | _] -> L;
        _Err -> [] 
    end.

%% @doc 获取指定类型NPC数据
-spec list_type(Type::non_neg_integer()) -> [#unit{}].
list_type(Type) ->
    case catch ets:match_object(unit_info, #unit{type = Type, _ = '_'}) of
        L = [_ | _] -> L;
        _ -> []
    end.

%% @doc 距离判断
-spec check_distance(#role{}, UnitId::tuple(), UnitBaseId::non_neg_integer(), Range::non_neg_integer()) -> true | false.
check_distance(#role{pos = #pos{map_id = MapId, x = X, y = Y}}, {_0, 0}, UnitBaseId, Range) -> %% 根据基础ID判断
    case map_unit_data:get(UnitBaseId) of 
        { MapId, DestX, DestY} -> abs(X - DestX) =< Range andalso abs(Y - DestY) =< Range;
        _ ->
            case unit_mgr:list(MapId, UnitBaseId) of
                [#unit{pos = #pos{map_id = MapId, x = DestX, y = DestY}} | _] -> abs(X - DestX) =< Range andalso abs(Y - DestY) =< Range;
                _ -> false
            end
    end;
check_distance(#role{pos = #pos{map_id = MapId, x = X, y = Y}}, {BattleId, UnitId}, UnitBaseId, Range) -> %% 地图单位
    case map_unit_data:get(UnitBaseId) of 
        { MapId, DestX, DestY} -> abs(X - DestX) =< Range andalso abs(Y - DestY) =< Range;
        _ ->
            case unit_mgr:info({BattleId, UnitId}) of
                {ok, #unit{pos = #pos{map_id = MapId, x = DestX, y = DestY}}} -> abs(X - DestX) =< Range andalso abs(Y - DestY) =< Range;
                _ -> false
            end 
    end.

%% ----------------------------------------------------
%% 内部处理
%% ----------------------------------------------------

init([]) ->
    ?INFO("[~w] 正在启动...", [?MODULE]),
    process_flag(trap_exit, true),
    ets:new(unit_info, [set, named_table, public, {keypos, #unit.id}]),
    State = #state{},
    ?INFO("[~w] 启动完成...", [?MODULE]),
    {ok, State}.

handle_call({fetch_ids, Num}, _From, State = #state{next_id = NextId}) ->
    {reply, {ok, lists:seq(NextId, (NextId + Num - 1))}, State#state{next_id = NextId + Num}};

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    ?INFO("[~w] 正在关闭...", [?MODULE]),
    ?INFO("[~w] 关闭完成", [?MODULE]),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% ----------------------------------------------------
%% 私有函数
%% ----------------------------------------------------
