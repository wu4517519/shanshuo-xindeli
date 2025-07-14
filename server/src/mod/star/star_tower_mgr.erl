%%----------------------------------------------------
%% "星命塔录像管理进程"
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(star_tower_mgr).
-behaviour(gen_server).
-export([
    ref_repaly/3
    ,get_relay_by_tower/1
    ,star_tower_role_replays/2
    ,do_ref_repaly/0
    ,gm_delete_replay/1
]).
-export([info/2, cast/2, call/2, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {}).
-include("common.hrl").
-include("star.hrl").
-include_lib("stdlib/include/ms_transform.hrl").

%% gm删除N天没登录玩家的个人录像
gm_delete_replay(N) ->
    LimitTime = date:unixtime() - ?day_s(N),
    case db:get_all("select rid, srv_id from role where logout_time < ? and login_time < ? ", [LimitTime, LimitTime], 60000) of
        {ok, L} ->
            Ids = [{Rid, Sid} || [Rid, Sid] <- L],
            Fun = fun(Id, Acc) ->
                Ms = ets:fun2ms(fun({{RoleId, _}, ReplayId, _}) when RoleId == Id -> ReplayId end),
                case catch ets:select(star_tower_other, Ms) of
                    L2 = [_ | _] ->
                        combat_replay_mgr:dec_replay_reference(L2),
                        [{Id, length(L2)} | Acc];
                    _ ->
                        Acc
                end
            end,
            DelInfo = lists:foldl(Fun, [], Ids),
            ?INFO("手动删除星命塔个人录像结果:~p", [DelInfo]),
            DelInfo;
        _ -> []
    end.

%% @doc 处理录像bug
do_ref_repaly() ->
    cast(?MODULE, do_ref_repaly).

%% @doc 战斗完录像处理
-spec ref_repaly(pos_integer(), #tower_replay_data{}, pos_integer()) -> ok.
ref_repaly(StarTower, Replay, MaxTower) ->
    cast(?MODULE, {ref, StarTower, Replay, MaxTower}).

%% @doc 获取指定层数的录像列表
-spec get_relay_by_tower(pos_integer()) -> [#tower_replay_data{}].
get_relay_by_tower(Tower) ->
    case catch ets:lookup(star_tower_replay, Tower) of
        [#star_tower_replay{replays = L}|_] -> [log_ver(I) || I <- L];
        _ -> []
    end.

log_ver({tower_replay_data, Type, Rid, Sid, Name, FaceId, Time, Power, ReplayId}) ->
    FaceUpdateTime = 0,
    FaceFile = <<>>,
    log_ver({tower_replay_data, Type, Rid, Sid, Name, FaceId, Time, Power, ReplayId, FaceUpdateTime, FaceFile});
log_ver(Log) ->
    Log.

%% @doc 获取指定层数的录像列表
-spec star_tower_role_replays(role_id(), pos_integer()) -> undefined | pos_integer().
star_tower_role_replays(RoleId, Tower) ->
    case ets:lookup(star_tower_other, {RoleId, Tower}) of
        [{{RoleId, Tower}, Id, Time}|_] -> {Id, Time};
        _ ->
            case dets:lookup(star_tower_other, {RoleId, Tower}) of
                [{{RoleId, Tower}, Id, Time}|_] ->
                    ets:insert(star_tower_other, {{RoleId, Tower}, Id, Time}),
                    {Id, Time};
                _ ->
                    undefined
            end
    end.

%% @doc  更新ets|dets信息
-spec update_ets(atom(), any(), ets | dets | all) -> ok.
update_ets(Tab, Data, ets) ->
    ets:insert(Tab, Data);
update_ets(Tab, Data, dets) ->
    dets:insert(Tab, Data);
update_ets(Tab, Data, all) ->
    ets:insert(Tab, Data),
    dets:insert(Tab, Data).

%% @doc IFNO信息请求
info(Pid, Info) -> Pid ! Info.

%% @doc CAST信息请求
cast(Pid, Info) -> gen_server:cast(Pid, Info).

%% @doc CALL同步调用
call(Pid, Info) ->
    ?CALL(Pid, Info).

%% @doc 启动进程
start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

init([]) ->
    ?INFO("[~w] 正在启动...", [?MODULE]),
    process_flag(trap_exit, true),
    dets:open_file(star_tower_replay, [{file, "./dets/star_tower_replay.dets"}, {keypos, #star_tower_replay.tower}]),
    ets:new(star_tower_replay, [set, named_table, public, {keypos, #star_tower_replay.tower}]),
    %% 主要用来存储角色最近通关的录像ID 预防被删 {{id, tower}, replay_id}
    dets:open_file(star_tower_other, [{file, "./dets/star_tower_other.dets"}, {keypos, 1}]),
    ets:new(star_tower_other, [set, named_table, public, {keypos, 1}]),
%%    ets:from_dets(star_tower_other, star_tower_other),
    load(),
    State = #state{},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

load() ->
    ets:from_dets(star_tower_replay, star_tower_replay),
    Fun =
    fun(E = #star_tower_replay{replays = L}, Acc) ->
            [E#star_tower_replay{replays = [log_ver(I) || I <- L]}|Acc]
    end,
    List = dets:foldl(Fun, [], star_tower_replay),
    put(star_tower_replay, List).

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(do_ref_repaly, State) ->
    List = get_replay(),
    Fun = fun(#star_tower_replay{replays = Replays}) ->
        case Replays of
            [#tower_replay_data{repaly_id = RepalyId}, #tower_replay_data{repaly_id = RepalyId}] ->
                combat_replay_mgr:acc_replay_reference(RepalyId),
                combat_replay_mgr:acc_replay_reference(RepalyId);
            _ -> ok
        end
    end,
    lists:map(Fun, List),
    {noreply, State};

handle_cast({ref, StarTower, Repaly = #tower_replay_data{rid = RId, time = Time, sid = SId, repaly_id = RepalyId}, MaxTower}, State) ->
    List = get_replay(),
    case lists:keyfind(StarTower, #star_tower_replay.tower, List) of
        false ->
            combat_replay_mgr:acc_replay_reference(RepalyId),
            combat_replay_mgr:acc_replay_reference(RepalyId),
            combat_replay_mgr:acc_replay_reference(RepalyId),
            NewRepaly = init(StarTower, Repaly),
            update_ets(star_tower_replay, NewRepaly, all),
            put(star_tower_replay, [NewRepaly|List]),
            %% 增加处理，如果挑战层数小于当前层数20层  则不记录个人录像, 保存录像时清除前20层的录像
            case StarTower =< (MaxTower - 20) of
                true -> ok;
                _ ->
                    do_del_replay2({RId, SId}, StarTower),
                    update_ets(star_tower_other, {{{RId, SId}, StarTower}, RepalyId, Time}, all),
                    %% 保存录像时 清除最大层数20层的录像
                    do_del_replay3({RId, SId}, MaxTower - 20, MaxTower - 20)
            end;
        Old = #star_tower_replay{replays = ReplayList} ->
            combat_replay_mgr:acc_replay_reference(RepalyId),
            NewReplayList = ref(ReplayList, Repaly),
            NewList = lists:keystore(StarTower, #star_tower_replay.tower, List, Old#star_tower_replay{replays = NewReplayList}),
            update_ets(star_tower_replay, Old#star_tower_replay{replays = NewReplayList}, all),
            put(star_tower_replay, NewList),
            case StarTower =< (MaxTower - 20) of
                true -> ok;
                _ ->
                    do_del_replay2({RId, SId}, StarTower),
                    update_ets(star_tower_other, {{{RId, SId}, StarTower}, RepalyId, Time}, all),
                    %% 保存录像时 清除最大层数20层的录像
                    do_del_replay3({RId, SId}, MaxTower - 20, MaxTower - 20)
            end
    end,
    {noreply, State};

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% 获取进程字典录像数据
get_replay() ->
    case get(star_tower_replay) of
        L when is_list(L) -> L;
        undefined -> []
    end.

%% 初始化一个通关录像
init(StarTower, Repaly) ->
    #star_tower_replay{
        tower = StarTower,
        replays = [
            Repaly#tower_replay_data{type = 1}
            ,Repaly#tower_replay_data{type = 2}
        ]
    }.

%% 处理录像替换
ref(ReplayList, Repaly) ->
    ref(ReplayList, Repaly, [], false).
ref([], _Repaly, L, _) ->
    L;
ref([#tower_replay_data{type = 1, time = OldTime, repaly_id = Id}|ReplayList], Repaly = #tower_replay_data{repaly_id = RepalyId, time = Time}, L, Flag)
    when Time < OldTime ->
%%    do_del_replay(Id),
    combat_replay_mgr:dec_replay_reference(Id),
    combat_replay_mgr:acc_replay_reference(RepalyId),

    ref(ReplayList, Repaly, [Repaly#tower_replay_data{type = 1}|L], Flag);
ref([#tower_replay_data{type = 2, power = OldPower, repaly_id = Id}|ReplayList], Repaly = #tower_replay_data{repaly_id = RepalyId, power = Power}, L, Flag)
    when Power < OldPower ->
%%    do_del_replay(Id),
    combat_replay_mgr:dec_replay_reference(Id),
    combat_replay_mgr:acc_replay_reference(RepalyId),

    ref(ReplayList, Repaly, [Repaly#tower_replay_data{type = 2}|L], Flag);
ref([Data|ReplayList], Repaly, L, Flag) ->
    ref(ReplayList, Repaly, [Data|L], Flag).
do_del_replay(Id) ->
    Ms = [{{'$1', '$2', '$3'}, [{'=:=','$2',Id}], ['$1', '$2']}],
    case catch ets:select(star_tower_other, Ms) of
        [_ | _] ->
            ok;
        _ ->
            combat_replay_mgr:dec_replay_reference(Id)
    end.
do_del_replay2(RoleId, Tower) ->
    case star_tower_role_replays(RoleId, Tower) of
        undefined -> ok;
        {Id, _} ->
            combat_replay_mgr:dec_replay_reference(Id)
%%            List = get_relay_by_tower(Tower),
%%            case lists:keyfind(Id, #tower_replay_data.repaly_id, List) of
%%                false -> combat_replay_mgr:dec_replay_reference(Id);
%%                _ ->
%%                    ok
%%            end
    end.
%% 保存录像时 清除最大层数20层前的录像
do_del_replay3(_RoleId, Start, End) when Start > End -> ok;
do_del_replay3(RoleId, 1, 1) ->
    case star_tower_role_replays(RoleId, 1) of
        {Id, _} ->
            combat_replay_mgr:dec_replay_reference(Id);
        _ -> ok
    end;
do_del_replay3(RoleId, Start, End) when Start == 1 ->
    case star_tower_role_replays(RoleId, Start) of
        {Id, _} ->
            combat_replay_mgr:dec_replay_reference(Id),
            do_del_replay3(RoleId, Start + 1, End);
        _ ->
            %% 第一层没录像, 正常情况下是有清除过的，直接清除1个录像就可以 (会有漏处理的情况)
            do_del_replay3(RoleId, End, End)
    end;
do_del_replay3(RoleId, Start, End) ->
    case star_tower_role_replays(RoleId, Start) of
        {Id, _} ->
            combat_replay_mgr:dec_replay_reference(Id);
        _ ->
            skip
    end,
    do_del_replay3(RoleId, Start + 1, End).
