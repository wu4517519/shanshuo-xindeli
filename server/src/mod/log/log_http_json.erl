%%----------------------------------------------------
%% json数据
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(log_http_json).
-behaviour(gen_server).
-export([save/3]).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {num = 0, list = []}).

-include("common.hrl").
-include("combat.hrl").
-include("role.hrl").
-include("formation.hrl").
-include("partner.hrl").
-include("arena_elite.hrl").
-include("vip.hrl").

-define(send_log_max, 50).

%% @doc 统计战斗数据
save(#role{m_vip = #m_vip{lev = VipLev}}, #combat_result{a_stat_info = AStatInfo, b_stat_info = BStatInfo}, CombatType) ->
    ALog = [{VipLev, ABid, AStar, CombatType} || #{object_bid := ABid, star := AStar} <- AStatInfo],
    BLog =
    case is_save_def(CombatType) of
        true ->
            [{VipLev, BBid, BStar, CombatType} || #{object_bid := BBid, star := BStar} <- BStatInfo];
        _ ->
            []
    end,
    AllLog = ALog ++ BLog,
    info({log, AllLog}).

%% @doc 进战斗时调用 保存本次战斗阵容日志
%%save(Role = #role{id = {Id, SrvId}, m_arena_elite = #m_arena_elite{lev = EliteLev, score = EliteScore}},
%%    #combat{type = Type, target_role_name = TarName, formation = Formations, attack_power = APower, defend_power = BPower},
%%    #combat_result{action_count = ActionCount, result = Result, a_stat_info = AStatInfo, b_stat_info = BStatInfo}, Info) ->
%%
%%    SessionId = string_util:md5(lists:concat([Id, ?b2l(SrvId), date:unixtime(), Type])),
%%    Log0 = log_util:role_to_map(Role, <<"virtual-currencies">>),
%%
%%    {?COMBAT_GROUP_A, AFormationType, _} = list_util:keyfind(?COMBAT_GROUP_A, 1, Formations, {?COMBAT_GROUP_A, 1, 1}),
%%    {?COMBAT_GROUP_B, BFormationType, _} = list_util:keyfind(?COMBAT_GROUP_B, 1, Formations, {?COMBAT_GROUP_B, 1, 1}),
%%
%%    PartnerInfo0 = lists:keysort(1, [{BidT, ObjName} || #{object_bid := BidT, object_name := ObjName} <- AStatInfo]),
%%    PartnerInfo = lists:sort([ObjName || {_, ObjName} <- PartnerInfo0]),
%%    ?DEBUG("log_http_ret== ~w", [SessionId]),
%%    TypeName = get_type_name(Type),
%%    Log1 = Log0#{"session_id" => SessionId, "compete" => 1, "formation_id" => AFormationType, "type" => TypeName, "bout" => ActionCount, "result" => Result,
%%        "mark" => APower, "info" => Info, "partner_info" => PartnerInfo, "phase" => EliteLev, "phase_mark" => EliteScore},
%%    do_save(AStatInfo, Log1),
%%%%    Fun = fun(#{pos := PosT, star := Star, object_name := ObjName, lev := Lev, object_bid := ObjectBid}) ->
%%%%        Pos = to_formation_pos(PosT, AFormationType),
%%%%        Log = Log1#{"location_id" => Pos, "partner_id" => ObjectBid, "partner_name" => ObjName, "partner_level" => Lev, "partner_star" => Star},
%%%%        DataL = maps:to_list(Log),
%%%%        info({log, DataL})
%%%%    end,
%%%%    lists:foreach(Fun, AStatInfo),
%%    case is_save_def(Type) of
%%        true ->
%%            BResult = util:if_true(Result == ?COMBAT_RESULT_WIN, ?COMBAT_RESULT_LOSE, ?COMBAT_RESULT_WIN),
%%            BPartnerInfo0 = lists:keysort(1, [{BidT, ObjName} || #{object_bid := BidT, object_name := ObjName} <- BStatInfo]),
%%            BPartnerInfo = lists:sort([ObjName || {_, ObjName} <- BPartnerInfo0]),
%%            do_save_def({Id, SrvId}, BStatInfo, TarName, #{"session_id" => SessionId, "compete" => 2, "formation_id" => BFormationType, "type" => Type, "bout" => ActionCount, "result" => BResult,
%%                "mark" => BPower, "info" => Info, "partner_info" => BPartnerInfo, "phase" => 0, "phase_mark" => 0});
%%        _ -> []
%%    end.
%%do_save_def(_RoleId, [], _Name, _MapsArge) -> ok;
%%do_save_def(RoleId, [#{master_id := RoleId}|_], _Name, _MapsArge) -> ok;
%%do_save_def(_, L = [#{master_id := {Id, SrvId}}| _], Name, #{"session_id" := SessionId, "compete" := 2, "formation_id" := BFormationType,
%%    "type" := Type, "bout" := ActionCount, "result" := BResult,
%%    "mark" := BPower, "info" := Info, "partner_info" := BPartnerInfo}) ->
%%    Log0 = log_util:role_to_map(#{id => Id, srv_id => SrvId, name => Name}, <<"virtual-currencies">>),
%%    Log1 = Log0#{
%%        "session_id" => SessionId,
%%        "compete" => 2,
%%        "formation_id" => BFormationType,
%%        "type" => Type,
%%        "bout" => ActionCount,
%%        "result" => BResult,
%%        "mark" => BPower,
%%        "info" => Info,
%%        "partner_info" => BPartnerInfo,
%%        "phase" => 0,
%%        "phase_mark" => 0
%%    },
%%    do_save(L, Log1).
%%do_save(StatInfo, Log1 = #{"formation_id" := FormationType}) ->
%%    Fun = fun(#{pos := PosT, star := Star, object_name := ObjName, lev := Lev, object_bid := ObjectBid}) ->
%%        ?DEBUG("log_http_ret== ~w", [ObjectBid]),
%%        Pos = to_formation_pos(PosT, FormationType),
%%        Log = Log1#{"location_id" => Pos, "partner_id" => ObjectBid, "partner_name" => ObjName, "partner_level" => Lev, "partner_star" => Star},
%%        DataL = maps:to_list(Log),
%%        info({log, DataL})
%%    end,
%%    ?DEBUG("log_http_ret== ~w", [FormationType]),
%%    lists:foreach(Fun, StatInfo).
%%to_formation_pos(Pos, FormationType) ->
%%    PosT2 = combat_target:logic_pos(Pos),
%%    case formation_data:get_formation(FormationType) of
%%        #formation_data{pos = PosLists} ->
%%            case lists:keyfind(PosT2, 2, PosLists) of
%%                {PosTemp, _} -> PosTemp;
%%                _ -> PosT2
%%            end;
%%        _ -> PosT2
%%    end.

%%get_type_name(?COMBAT_TYPE_TEST) -> <<"测试"/utf8>>;
%%get_type_name(?COMBAT_TYPE_ARENA) -> <<"竞技场"/utf8>>;
%%get_type_name(?COMBAT_TYPE_CHAPTER) -> <<"剧情副本"/utf8>>;
%%get_type_name(?COMBAT_TYPE_BOSS) -> <<"BOSS"/utf8>>;
%%get_type_name(?COMBAT_TYPE_WORLD_BOSS) -> <<"世界BOSS"/utf8>>;
%%get_type_name(?COMBAT_TYPE_ADVENTURE) -> <<"神界冒险"/utf8>>;
%%get_type_name(?COMBAT_TYPE_TOWER) -> <<"星命塔"/utf8>>;
%%get_type_name(?COMBAT_TYPE_GUILD_DUN) -> <<"联盟副本"/utf8>>;
%%get_type_name(?COMBAT_TYPE_ARENA_CHAMPION) -> <<"竞技场冠军赛"/utf8>>;
%%get_type_name(?COMBAT_TYPE_ENDLESS) -> <<"无尽试炼"/utf8>>;
%%get_type_name(?COMBAT_TYPE_HOLIDAY_BOSS) -> <<"活动BOSS"/utf8>>;
%%get_type_name(?COMBAT_TYPE_ESCORT) -> <<"萌兽夺宝"/utf8>>;
%%get_type_name(?COMBAT_TYPE_DUN_STONE) -> <<"材料副本"/utf8>>;
%%get_type_name(?COMBAT_TYPE_GUILD_WAR) -> <<"联盟战"/utf8>>;
%%get_type_name(?COMBAT_TYPE_PRIMUS) -> <<"星河神殿"/utf8>>;
%%get_type_name(?COMBAT_TYPE_SKY_LADDER) -> <<"跨服天梯"/utf8>>;
%%get_type_name(?COMBAT_TYPE_EXPEDITION) -> <<"远征"/utf8>>;
%%get_type_name(?COMBAT_TYPE_HOLIDAY_MAKE) -> <<"元宵活动BOSS"/utf8>>;
%%get_type_name(?COMBAT_TYPE_ARENA_ELITE) -> <<"精英赛常规赛"/utf8>>;
%%get_type_name(?COMBAT_TYPE_ARENA_ELITE_KING) -> <<"精英赛王者赛"/utf8>>;
%%get_type_name(?COMBAT_TYPE_ELEMENT_TEMPLE) -> <<"元素神殿"/utf8>>;


%%%% @doc 伙伴战斗日志
%%log_combat_partner(Log = #{}) ->
%%    DataL = [],
%%    info({log, DataL}),
%%    ok.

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
    State = #state{},
%%    util:set_timer(tick_timer, 300000, tick),
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

%%handle_info({log, Log}, State = #state{num = ?send_log_max, list = List}) ->
%%    ?DEBUG("log_http_ret== ~w", [length(List)]),
%%    do_send([Log | List]),
%%    {noreply, State#state{num = 0, list = []}};
%%
%%handle_info({log, Log}, State = #state{num = Num, list = List}) ->
%%    ?DEBUG("log_http_ret== ~w", [Num]),
%%    {noreply, State#state{num = Num + 1, list = [Log | List]}};
%%
%%handle_info(tick, State = #state{num = _Num, list = List}) ->
%%    do_send(List),
%%    util:set_timer(tick_timer, 300000, tick),
%%    {noreply, State#state{num = 0, list = []}};

handle_info({log, LogList}, State = #state{list = OldList}) ->
    case get(log_timer) of
        undefined ->
            put(log_timer, erlang:send_after(630000, self(), send));
        _ ->
            skip
    end,
    NewList = merge_list(OldList, LogList),
    {noreply, State#state{list = NewList}};
handle_info(send, State = #state{list = OldList}) ->
    Now = date:unixtime(),
    {SendLogList, NewList, MinNextTime} = filter_list(OldList, Now, [], [], 0),
    do_send(SendLogList),
    case MinNextTime > 0 of
        true ->
            put(log_timer, erlang:send_after(max(30, MinNextTime + 630 - Now) * 1000, self(), send));
        _ ->
            erase(log_timer)
    end,
    {noreply, State#state{list = NewList}};
handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State = #state{list = List}) ->
    NewList = [{Log, Num} || {Log, Num, _} <- List],
    do_send(NewList),
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%%do_send([]) ->
%%    ok;
%%do_send(List) ->
%%    Data = lists:flatten(json:encode({struct,[{data,[{struct,Log} || Log <- List]}]})),
%%    log_http:do_send("pvp/pvp", [{data, Data}]),
%%    ok.
%%%===================================================================
%%% Internal functions
%%%===================================================================
%% 得到战斗类型名字
get_type_name(CombatType) ->
    case combat_type_data:get_combat_name(CombatType) of
        undefined -> CombatType;
        Name -> Name
    end.

%%判断是否要上报防守方的阵容
is_save_def(?COMBAT_TYPE_ARENA_CHAMPION) -> true;
is_save_def(_Type) -> false.

%%合并相同项
merge_list(OldList, []) ->
    OldList;
merge_list(OldList, [Log | Rest]) ->
    case lists:keyfind(Log, 1, OldList) of
        {Log, Num, UnixTime} ->
            NewLog = {Log, Num + 1, UnixTime},
            NewList = lists:keyreplace(Log, 1, OldList, NewLog),
            merge_list(NewList, Rest);
        _ ->
            NewList = [{Log, 1, date:unixtime()} | OldList],
            merge_list(NewList, Rest)
    end;
merge_list(OldList, _) ->
    OldList.

%%筛选上报的日志
filter_list([], _, SendList, KeepList, MinUnixTime) ->
    {SendList, KeepList, MinUnixTime};
filter_list([{Log, Num, UnixTime} | Rest], Now, SendList, KeepList, MinUnixTime) when Now >= (UnixTime + 600) ->
    filter_list(Rest, Now, [{Log, Num} | SendList], KeepList, MinUnixTime);
filter_list([{Log, Num, UnixTime} | Rest], Now, SendList, KeepList, MinUnixTime) ->
    NewMinUnixTime =
    case MinUnixTime > 0 of
        true ->
            min(UnixTime, MinUnixTime);
        _ ->
            UnixTime
    end,
    filter_list(Rest, Now, SendList, [{Log, Num, UnixTime} | KeepList], NewMinUnixTime);
filter_list(_, _, SendList, KeepList, MinUnixTime) ->
    {SendList, KeepList, MinUnixTime}.

%%上报日志
do_send([]) ->
    ok;
do_send([{{VipLev, BBid, BStar, CombatType}, Num} | Rest]) ->
    NewName = case partner_data:get_base(BBid) of
                  #partner_base_data{name = Name} ->
                      Name;
                  _ ->
                      ?LS("未知名字")
              end,
    CombatName = get_type_name(CombatType),
    log:save(combat_end, {VipLev, NewName, BStar, CombatName, Num}),
    do_send(Rest);
do_send(_) ->
    ok.
