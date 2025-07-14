%%----------------------------------------------------
%% 副本管理进程
%%
%% @author yzq<741287960@qq.com>
%%----------------------------------------------------
-module(dungeon_mgr).
-behaviour(gen_server).
-export([
    ref_repaly/2,
    get_relay_by_dun/1,
    get_role_rank/1
]).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {}).
-include("common.hrl").
-include("dungeon.hrl").

%% @doc 战斗完录像处理
-spec ref_repaly(pos_integer(), #dungeon_replay_log{}) -> ok.
ref_repaly(DunId, Replay) ->
    cast({ref, DunId, Replay}).

%% @doc 获取指定层数的录像列表
-spec get_relay_by_dun(pos_integer()) -> [#dungeon_replay_log{}].
get_relay_by_dun(DunId) ->
    case catch ets:lookup(dungeon_replay, DunId) of
        [#dungeon_replay{replays = L}|_] -> [log_ver(I) ||  I <- L];
        _ -> []
    end.

%% @doc 获取玩家超越百分比
-spec get_role_rank(pos_integer()) -> [#dungeon_replay_log{}].
get_role_rank(RoleId) ->
    case catch ets:lookup(dungeon_info, RoleId) of
        [{_, DunId}|_] ->
            Size = ets:info(dungeon_info, size),
            Ms = [{{'$1', '$2'}, [{'>','$2',DunId}], ['$1', '$2']}],
            case catch ets:select(dungeon_info, Ms) of
                L when is_list(L) ->
                    util:ceil((Size - length(L)) * 1000 * 100 / Size);
                _ ->
                    1000
            end;
        _ -> 1000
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
info(Info) -> ?MODULE ! Info.

%% @doc CAST信息请求
cast(Info) -> gen_server:cast(?MODULE, Info).

%% @doc CALL同步调用
call(Info) ->
    ?CALL(?MODULE, Info).

start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

init([]) ->
    ?INFO("[~w] 正在启动...", [?MODULE]),
    process_flag(trap_exit, true),
    dets:open_file(dungeon_replay, [{file, "./dets/dungeon_replay.dets"}, {keypos, #dungeon_replay.dun_id}]),
    ets:new(dungeon_replay, [set, named_table, public, {keypos, #dungeon_replay.dun_id}]),

    %% 保存玩家推图信息 处理推图超越全服玩家百分比
    dets:open_file(dungeon_info, [{file, "./dets/dungeon_info.dets"}, {keypos, 1}]),
    ets:new(dungeon_info, [set, named_table, public, {keypos, 1}]),
    ets:from_dets(dungeon_info, dungeon_info),

    load(),
    State = #state{},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

load() ->
    ets:from_dets(dungeon_replay, dungeon_replay),
    Fun =
        fun(E = #dungeon_replay{replays = L}, Acc) ->
                [E#dungeon_replay{replays = [log_ver(I) || I <- L]}|Acc]
        end,
    List = dets:foldl(Fun, [], dungeon_replay),
    put(dungeon_replay, List).

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast({ref, DunId, Repaly = #dungeon_replay_log{}}, State) ->
    List = get_replay(),
    case lists:keyfind(DunId, #dungeon_replay.dun_id, List) of
        false ->
            NewRepaly = init(DunId, Repaly),
            update_ets(dungeon_replay, NewRepaly, all),
            put(dungeon_replay, [NewRepaly|List]);
        Old = #dungeon_replay{replays = ReplayList} ->
            NewReplayList = ref(ReplayList, Repaly),
            NewList = lists:keystore(DunId, #dungeon_replay.dun_id, List, Old#dungeon_replay{replays = NewReplayList}),
            update_ets(dungeon_replay, Old#dungeon_replay{replays = NewReplayList}, all),
            put(dungeon_replay, NewList)
    end,
    {noreply, State};

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    L = ets:tab2list(dungeon_info),
    dets:insert(dungeon_info, L),
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% 获取进程字典录像数据
get_replay() ->
    case get(dungeon_replay) of
        L when is_list(L) -> L;
        undefined -> []
    end.

%% 初始化一个通关录像
init(DunId, Repaly = #dungeon_replay_log{repaly_id = RepalyId}) ->
    combat_replay_mgr:acc_replay_reference(RepalyId),
    combat_replay_mgr:acc_replay_reference(RepalyId),
    combat_replay_mgr:acc_replay_reference(RepalyId),
    #dungeon_replay{
        dun_id = DunId,
        replays = [
            Repaly#dungeon_replay_log{type = 1},
            Repaly#dungeon_replay_log{type = 2},
            Repaly#dungeon_replay_log{type = 3}]
    }.

ref(ReplayList, Repaly) ->
    ref(ReplayList, Repaly, [], false).
ref([], _Repaly, L, _) ->
    L;
ref([#dungeon_replay_log{type = 1, time = OldTime, repaly_id = Id}|ReplayList], Repaly = #dungeon_replay_log{time = Time, repaly_id = NewId}, L, Flag)
    when Time < OldTime ->
    combat_replay_mgr:dec_replay_reference(Id),
    combat_replay_mgr:acc_replay_reference(NewId),
    ref(ReplayList, Repaly, [Repaly#dungeon_replay_log{type = 1}|L], Flag);
ref([#dungeon_replay_log{type = 2, power = OldPower, repaly_id = Id}|ReplayList], Repaly = #dungeon_replay_log{power = Power, repaly_id = NewId}, L, Flag)
    when Power < OldPower ->
    combat_replay_mgr:dec_replay_reference(Id),
    combat_replay_mgr:acc_replay_reference(NewId),
    ref(ReplayList, Repaly, [Repaly#dungeon_replay_log{type = 2}|L], Flag);
ref([#dungeon_replay_log{type = 3, repaly_id = Id}|ReplayList], Repaly = #dungeon_replay_log{repaly_id = NewId}, L, Flag) ->
    combat_replay_mgr:dec_replay_reference(Id),
    combat_replay_mgr:acc_replay_reference(NewId),
    ref(ReplayList, Repaly, [Repaly#dungeon_replay_log{type = 3}|L], Flag);
ref([Data|ReplayList], Repaly, L, Flag) ->
    ref(ReplayList, Repaly, [Data|L], Flag).

log_ver({dungeon_replay_log, Type, Rid, Sid, Name, FaceId, Time, Power, ReplayId}) ->
    FaceUpdateTime = 0,
    FaceFile = <<>>,
    log_ver({dungeon_replay_log, Type, Rid, Sid, Name, FaceId, Time, Power, ReplayId, FaceUpdateTime, FaceFile});
log_ver(Log = #dungeon_replay_log{}) ->
    Log.
