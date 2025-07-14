%%----------------------------------------------------
%% 录像大厅
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(replay_hall_mgr).
-behaviour(gen_server).
-export([save/2, zero_update/1]).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {min = 0, max = 0}).
-include("common.hrl").
-include("replay_hall.hrl").
-include("combat_replay.hrl").
-include("combat.hrl").
-include("cluster_dynamic_group.hrl").
-include_lib("stdlib/include/ms_transform.hrl").

-define(replay_info_cache_max, 5000).
-define(replay_info_cache_max2, 10000).

%% @doc 录像数据保存处理
-spec save(pos_integer(), #combat_replay{}) -> ok.
save(ReplayId, #combat_replay{info = ReplayInfo = #replay_info{a_rid = {_, ASrvId}, combat_type = ?COMBAT_TYPE_SKY_LADDER}}) ->
    NewReplayInfo = ReplayInfo#replay_info{id = {ReplayId, ASrvId}},
    cluster_dynamic_group:group_cast(?cluster_group_type_normal, ?MODULE, info, [{save, NewReplayInfo}]);
save(ReplayId, #combat_replay{info = ReplayInfo = #replay_info{combat_type = ?COMBAT_TYPE_ARENA_CLUSTER_CHAMPION}}) ->
    Sid = sys_env:get(arena_cluster_champion_srv_id, cluster_dynamic_group:group_main_srvid(?cluster_group_type_normal)),
    NewReplayInfo = ReplayInfo#replay_info{id = {ReplayId, Sid}},
    cluster_dynamic_group:group_cast(?cluster_group_type_normal, ?MODULE, info, [{save, NewReplayInfo}]);
save(ReplayId, #combat_replay{info = ReplayInfo = #replay_info{combat_type = ?COMBAT_TYPE_ARENA_PEAK_CHAMPION}}) ->
    Sid = sys_lib:srv_id(),
    NewReplayInfo = ReplayInfo#replay_info{id = {ReplayId, Sid}},
    cluster_dynamic_group:group_cast(?cluster_group_type_normal, ?MODULE, info, [{save, NewReplayInfo}]);
save(ReplayId, #combat_replay{info = ReplayInfo = #replay_info{}}) ->
    NewReplayInfo = ReplayInfo#replay_info{id = ReplayId},
    info({save, NewReplayInfo});
save(_, _) ->
    ok.

%% @doc 0点更新
zero_update(WeekNum) ->
    info({zero_update, WeekNum}).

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
    d_ets_lib:new_d_ets(replay_role, "dets/replay_role.dets", #replay_role.key, set),
    d_ets_lib:load_dets_to_ets(replay_role, undefined),
    d_ets_lib:new_d_ets(replay, "dets/replay.dets", #replay.id, set),
    d_ets_lib:load_dets_to_ets(replay, undefined),
    util:set_timer(loop_del, {3, util:rand(0,40), util:rand(0,59)}, loop_del),
    load_type(),
    new_partner_change(),
    State = #state{},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

%% 加载一个录像信息
handle_info({loaded_replay_info, ReplayId}, State = #state{max = Max}) ->
    erase(put(ReplayId, Max)),
    put(Max, ReplayId),
    set_del_cache_timer(State),
    {noreply, State#state{max = Max + 1}};

%% 删除一个录像缓存信息
handle_info(del_cache_replay_info, State = #state{min = Min}) ->
    case erase(Min) of
        undefined -> skip;
        ReplayId ->
            erase(ReplayId),
            Tab = combat_replay_mgr:replay_info_tab(ReplayId),
            case ets:lookup(Tab, ReplayId) of
                [Info = #replay_info{}] ->
                    combat_replay_mgr:save_replay_info(Info),
                    ets:delete(Tab, ReplayId);
                _ -> skip
            end
    end,
    erase(del_cache_timer),
    set_del_cache_timer(State),
    {noreply, State#state{min = Min + 1}};

%% 录像加载
handle_info(load_type, State) ->
    load_type(),
    {noreply, State};

%% 清录录像信息
handle_info(gm_clear, State) ->
    ?INFO("GM清空录像数据"),
    [combat_replay_mgr:dec_replay_reference(Id) || #replay{id = Id} <- ets:tab2list(replay), is_integer(Id)],
    [[combat_replay_mgr:dec_replay_reference(Id) || Id <- List, is_integer(Id)] || #replay_role{list = List} <- ets:tab2list(replay_role)],
    d_ets_lib:clear_d_ets(replay),
    d_ets_lib:clear_d_ets(replay_role),
    d_ets_lib:clear_d_ets(replay_info_1),
    d_ets_lib:clear_d_ets(replay_info_2),
    {noreply, State};

%% 每周热门播放统计
handle_info({add_hot, Id}, State) ->
    calc_hot_replay(Id),
    {noreply, State};

%% 0点更新
handle_info({zero_update, WeekNum}, State) ->
    case WeekNum of
        1 ->
            ?INFO("清空周热门录像:~w", [WeekNum]),
            d_ets_lib:clear_d_ets(replay_role, ?replay_type_hot);
        _ -> pass
    end,
    new_partner_change(),
    {noreply, State};

%% @doc 录像数据保存
handle_info({save, ReplayInfo = #replay_info{id = ReplayId, a_plist = APlist, b_plist = BPlist, round = Round}}, State) ->
    do_save(ReplayInfo),
    save_new_partner_replay(ReplayId, APlist, BPlist, Round),
    {noreply, State};

%% 定时删除记录
handle_info(loop_del, State) ->
    Timeout = date:unixtime() - ?replay_timeout,
    ?INFO("删除过期录像", []),
    Ms = ets:fun2ms(fun(#replay{id = Id, time = Time}) when Time < Timeout -> Id end),
    L = ets:select(replay, Ms),
    [d_ets_lib:clear_d_ets(replay, Id) || Id <- L],
    Fun = fun(ReplayId) when is_integer(ReplayId) ->
                combat_replay_mgr:dec_replay_reference(ReplayId);
            ({ReplayId, SrvId}) ->
                cluster_lib:cast(SrvId, combat_replay_mgr, dec_cluster_replay_reference, [{ReplayId, SrvId}]);
            (_) ->
                skip
        end,
    lists:foreach(Fun, L),
    ?INFO("删除过期录像完成:~w", [length(L)]),
    util:set_timer(loop_del, {3, util:rand(0,40), util:rand(0,59)}, loop_del),
    {noreply, State};

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    d_ets_lib:save(replay_role),
    d_ets_lib:save(replay),
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% @doc 判断新英雄是否有变化
new_partner_change()->
    NewBid = video_data:get_const(fresh_hero_id),
    OldBid = sys_env:get(replay_hall_new_partner_bid),
    case NewBid =:= OldBid of
        true ->
            pass;
        false ->
            sys_env:save(replay_hall_new_partner_bid, NewBid),
            ?INFO("有新英雄id:~w, 清空原新英雄录像:~w", [NewBid, OldBid]),
            #replay_role{list = L} = replay_hall_lib:get_role_replay(?replay_type_new_partner),
            [combat_replay_mgr:dec_replay_reference(ReplayId1) || ReplayId1 <- L],
            d_ets_lib:clear_d_ets(replay_role, ?replay_type_new_partner)
    end.

%% @doc 判断是否有新英雄
have_new_partner(L, NewBid) ->
    lists:keymember(NewBid, #replay_partner.bid, L).

%% @doc 数据保存处理
do_save(ReplayInfo = #replay_info{combat_type = ?COMBAT_TYPE_PK = CombatType, round = Round, b_rid = BRoleId = {TRid, _}, b_lev = BLev, b_rank = BRank, b_power = BPower, a_rid = ARoleId, a_lev = ALev, a_power = APower, a_rank = ARank, id = ReplayId, time = Time}) when TRid > 0 ->
    save_replay_info(ReplayInfo),
    Key = {ARoleId, ?replay_type_role_all},
    RoleReplay = #replay_role{list = List} = replay_hall_lib:get_role_replay(Key),
    {NewList, DelList} = list_util:split(?replay_role_num, [ReplayId | List]),
    NewRoleReplay = RoleReplay#replay_role{list = NewList},
    combat_replay_mgr:acc_replay_reference(ReplayId),
    [combat_replay_mgr:dec_replay_reference(ReplayId1) || ReplayId1 <- DelList],
    d_ets_lib:save_d_ets(replay_role, NewRoleReplay),
    LimitRound = video_data:get_const(public_round_condition),
    case Round >= LimitRound of
        true ->
            del_same_replay(false, ARoleId, BRoleId, ?replay_type_pk),
            Replay = #replay{
                        id = ReplayId, time = Time, combat_type = CombatType, type = ?replay_type_pk
                        ,a_rid = ARoleId, a_cond_val = ARank, a_lev = ALev, a_power = APower
                        ,b_rid = BRoleId, b_cond_val = BRank, b_lev = BLev, b_power = BPower
                },
            combat_replay_mgr:acc_replay_reference(ReplayId),
            d_ets_lib:save_d_ets(replay, Replay),
            add_type(?replay_type_pk, ReplayId);
        _ -> pass
    end;
do_save(ReplayInfo = #replay_info{combat_type = ?COMBAT_TYPE_GUILD_WAR = CombatType, round = Round, b_rid = BRoleId = {TRid, _}, b_lev = BLev, b_rank = BRank, b_power = BPower, a_rid = ARoleId, a_lev = ALev, a_power = APower, a_rank = ARank, id = ReplayId, time = Time}) when TRid > 0 ->
    save_replay_info(ReplayInfo),
    Key = {ARoleId, ?replay_type_role_all},
    RoleReplay = #replay_role{list = List} = replay_hall_lib:get_role_replay(Key),
    {NewList, DelList} = list_util:split(?replay_role_num, [ReplayId | List]),
    NewRoleReplay = RoleReplay#replay_role{list = NewList},
    combat_replay_mgr:acc_replay_reference(ReplayId),
    [combat_replay_mgr:dec_replay_reference(ReplayId1) || ReplayId1 <- DelList],
    d_ets_lib:save_d_ets(replay_role, NewRoleReplay),
    LimitRound = video_data:get_const(public_round_condition),
    case Round >= LimitRound of
        true ->
            del_same_replay(false, ARoleId, BRoleId, ?replay_type_guild_war),
            Replay = #replay{
                        id = ReplayId, time = Time, combat_type = CombatType, type = ?replay_type_guild_war
                        ,a_rid = ARoleId, a_cond_val = ARank, a_lev = ALev, a_power = APower
                        ,b_rid = BRoleId, b_cond_val = BRank, b_lev = BLev, b_power = BPower
                },
            combat_replay_mgr:acc_replay_reference(ReplayId),
            d_ets_lib:save_d_ets(replay, Replay),
            add_type(?replay_type_guild_war, ReplayId);
        _ -> pass
    end;
do_save(ReplayInfo = #replay_info{combat_type = ?COMBAT_TYPE_ARENA = CombatType, round = Round, b_rid = BRoleId = {TRid, _}, b_lev = BLev, b_rank = BRank, b_power = BPower, a_rid = ARoleId, a_lev = ALev, a_power = APower, a_rank = ARank, id = ReplayId, time = Time}) when TRid > 0 ->
    save_replay_info(ReplayInfo),
    Key = {ARoleId, ?replay_type_role_all},
    RoleReplay = #replay_role{list = List} = replay_hall_lib:get_role_replay(Key),
    {NewList, DelList} = list_util:split(?replay_role_num, [ReplayId | List]),
    NewRoleReplay = RoleReplay#replay_role{list = NewList},
    combat_replay_mgr:acc_replay_reference(ReplayId),
    [combat_replay_mgr:dec_replay_reference(ReplayId1) || ReplayId1 <- DelList],
    d_ets_lib:save_d_ets(replay_role, NewRoleReplay),
    LimitRank = video_data:get_const(area_video_condition),
    LimitRound = video_data:get_const(public_round_condition),
    case Round >= LimitRound andalso ((ARank =< LimitRank andalso ARank > 0) orelse (BRank =< LimitRank andalso BRank > 0)) of
        true ->
            del_same_replay(false, ARoleId, BRoleId, ?replay_type_arena),
            Replay = #replay{
                        id = ReplayId, time = Time, combat_type = CombatType, type = ?replay_type_arena
                        ,a_rid = ARoleId, a_cond_val = ARank, a_lev = ALev, a_power = APower
                        ,b_rid = BRoleId, b_cond_val = BRank, b_lev = BLev, b_power = BPower
                },
            combat_replay_mgr:acc_replay_reference(ReplayId),
            d_ets_lib:save_d_ets(replay, Replay),
            add_type(?replay_type_arena, ReplayId);
        _ -> pass
    end;
do_save(ReplayInfo = #replay_info{combat_type = ?COMBAT_TYPE_ARENA_CHAMPION, sec_type = SecType, round = Round, b_rid = BRoleId = {BRid, _}, b_lev = BLev, b_rank = BRank, b_power = BPower, a_rid = ARoleId = {ARid, _}, a_lev = ALev, a_power = APower, a_rank = ARank, id = ReplayId, time = Time, ext = Ext}) when BRid > 0 ->
    save_replay_info(ReplayInfo),
    case ARid > 0 of
        true ->
            AKey = {ARoleId, ?replay_type_role_all},
            ARoleReplay = #replay_role{list = AList} = replay_hall_lib:get_role_replay(AKey),
            {ANewList, ADelList} = list_util:split(?replay_role_num, [ReplayId | AList]),
            ANewRoleReplay = ARoleReplay#replay_role{list = ANewList},
            combat_replay_mgr:acc_replay_reference(ReplayId),
            [combat_replay_mgr:dec_replay_reference(ReplayId1) || ReplayId1 <- ADelList],
            d_ets_lib:save_d_ets(replay_role, ANewRoleReplay);
        _ ->
            pass
    end,
    case BRid > 0 of
        true ->
            BKey = {BRoleId, ?replay_type_role_all},
            BRoleReplay = #replay_role{list = BList} = replay_hall_lib:get_role_replay(BKey),
            {BNewList, BDelList} = list_util:split(?replay_role_num, [ReplayId | BList]),
            BNewRoleReplay = BRoleReplay#replay_role{list = BNewList},
            combat_replay_mgr:acc_replay_reference(ReplayId),
            [combat_replay_mgr:dec_replay_reference(ReplayId1) || ReplayId1 <- BDelList],
            d_ets_lib:save_d_ets(replay_role, BNewRoleReplay);
        _ ->
            pass
    end,
    LimitRound = video_data:get_const(public_round_condition),
    ?DEBUG("冠军赛录像处理:~w", [Ext]),
    case (Round >= LimitRound andalso BRid > 0 andalso ARid > 0) orelse SecType >= 20 orelse list_util:keyfind(is_guess, Ext, false) of
        true ->
            Replay = #replay{
                        id = ReplayId, time = Time, combat_type = ?COMBAT_TYPE_ARENA_CHAMPION, type = ?replay_type_arena_champion, sec_type = SecType
                        ,a_rid = ARoleId, a_cond_val = ARank, a_lev = ALev, a_power = APower
                        ,b_rid = BRoleId, b_cond_val = BRank, b_lev = BLev, b_power = BPower
                },
            combat_replay_mgr:acc_replay_reference(ReplayId),
            d_ets_lib:save_d_ets(replay, Replay),
            add_type(?replay_type_arena_champion, ReplayId);
        _ -> pass
    end;
do_save(ReplayInfo = #replay_info{combat_type = ?COMBAT_TYPE_ARENA_CLUSTER_CHAMPION, sec_type = SecType, round = Round, b_rid = BRoleId = {BRid, BSid}, b_lev = BLev, b_rank = BRank, b_power = BPower, a_rid = ARoleId = {ARid, ASid}, a_lev = ALev, a_power = APower, a_rank = ARank, id = ReplayId, time = Time, ext = Ext}) when BRid > 0 ->
    save_replay_info(ReplayInfo),
    case ARid > 0 andalso sys_lib:is_local(ARoleId) andalso ASid =/= <<>> andalso ASid =/= <<"robot">> of
        true ->
            AKey = {ARoleId, ?replay_type_role_all},
            ARoleReplay = #replay_role{list = AList} = replay_hall_lib:get_role_replay(AKey),
            {ANewList, ADelList} = list_util:split(?replay_role_num, [ReplayId | AList]),
            ANewRoleReplay = ARoleReplay#replay_role{list = ANewList},
            combat_replay_mgr:acc_replay_reference(ReplayId),
            [combat_replay_mgr:dec_replay_reference(ReplayId1) || ReplayId1 <- ADelList],
            d_ets_lib:save_d_ets(replay_role, ANewRoleReplay);
        _ ->
            pass
    end,
    case BRid > 0 andalso sys_lib:is_local(BRoleId) andalso BSid =/= <<>> andalso BSid =/= <<"robot">> of
        true ->
            BKey = {BRoleId, ?replay_type_role_all},
            BRoleReplay = #replay_role{list = BList} = replay_hall_lib:get_role_replay(BKey),
            {BNewList, BDelList} = list_util:split(?replay_role_num, [ReplayId | BList]),
            BNewRoleReplay = BRoleReplay#replay_role{list = BNewList},
            combat_replay_mgr:acc_replay_reference(ReplayId),
            [combat_replay_mgr:dec_replay_reference(ReplayId1) || ReplayId1 <- BDelList],
            d_ets_lib:save_d_ets(replay_role, BNewRoleReplay);
        _ ->
            pass
    end,
    LimitRound = video_data:get_const(public_round_condition),
    ?DEBUG("周冠军赛录像处理:~w", [Ext]),
    case (Round >= LimitRound andalso BRid > 0 andalso ARid > 0) orelse SecType >= 20 orelse list_util:keyfind(is_guess, Ext, false) of
        true ->
            Replay = #replay{
                        id = ReplayId, time = Time, combat_type = ?COMBAT_TYPE_ARENA_CLUSTER_CHAMPION, type = ?replay_type_arena_cluster_champion, sec_type = SecType
                        ,a_rid = ARoleId, a_cond_val = ARank, a_lev = ALev, a_power = APower
                        ,b_rid = BRoleId, b_cond_val = BRank, b_lev = BLev, b_power = BPower
                },
            combat_replay_mgr:acc_replay_reference(ReplayId),
            d_ets_lib:save_d_ets(replay, Replay),
            add_type(?replay_type_arena_cluster_champion, ReplayId);
        _ -> pass
    end;
do_save(ReplayInfo = #replay_info{combat_type = ?COMBAT_TYPE_SKY_LADDER = CombatType, b_rid = BRoleId = {TRid, BSrvId}, a_rid = ARoleId, id = {ReplayId, ASrvId}, a_rank = ARank, b_lev = BLev, b_rank = BRank, b_power = BPower, time = Time, a_lev = ALev, a_power = APower, ret = Ret}) when TRid > 0 ->
    save_replay_info(ReplayInfo),
    case sys_lib:is_local(ASrvId) of
        true ->
            Key = {ARoleId, ?replay_type_role_all},
            RoleReplay = #replay_role{list = List} = replay_hall_lib:get_role_replay(Key),
            {NewList, DelList} = list_util:split(?replay_role_num, [{ReplayId, ASrvId} | List]),
            NewRoleReplay = RoleReplay#replay_role{list = NewList},
            cluster_lib:cast(ASrvId, combat_replay_mgr, acc_replay_reference, [ReplayId]),
            [cluster_lib:cast(SrvId1, combat_replay_mgr, dec_cluster_replay_reference, [{ReplayId1, SrvId1}]) || {ReplayId1, SrvId1} <- DelList],
            d_ets_lib:save_d_ets(replay_role, NewRoleReplay);
        _ ->
            skip
    end,
    LimitRank = sky_ladder_data:get_const(watch_rank),
    case BSrvId =/= <<"robot">> andalso ((ARank =/= 0 andalso ARank =< LimitRank) orelse (BRank =/= 0 andalso BRank =< LimitRank)) andalso Ret =:= 1 of
        true ->
            del_same_replay(true, ARoleId, BRoleId, ?replay_type_sky_ladder),
            Replay = #replay{
                id = {ReplayId, ASrvId}, time = Time, combat_type = CombatType, type = ?replay_type_sky_ladder
                ,a_rid = ARoleId, a_cond_val = ARank, a_lev = ALev, a_power = APower
                ,b_rid = BRoleId, b_cond_val = BRank, b_lev = BLev, b_power = BPower
            },
            cluster_lib:cast(ASrvId, combat_replay_mgr, acc_replay_reference, [ReplayId]),
            d_ets_lib:save_d_ets(replay, Replay),
            add_type(?replay_type_sky_ladder, ReplayId, ASrvId);
        _ -> pass
    end;
do_save(ReplayInfo = #replay_info{combat_type = ?COMBAT_TYPE_ARENA_ELITE, b_rid = {TRid, _}, a_rid = ARoleId, id = ReplayId}) when TRid > 0 -> %% 只用加在个人记录里的
    save_replay_info(ReplayInfo),
    Key = {ARoleId, ?replay_type_role_all},
    RoleReplay = #replay_role{list = List} = replay_hall_lib:get_role_replay(Key),
    {NewList, DelList} = list_util:split(?replay_role_num, [ReplayId | List]),
    NewRoleReplay = RoleReplay#replay_role{list = NewList},
    combat_replay_mgr:acc_replay_reference(ReplayId),
    [combat_replay_mgr:dec_replay_reference(ReplayId1) || ReplayId1 <- DelList],
    d_ets_lib:save_d_ets(replay_role, NewRoleReplay);
do_save(_) ->
    ok.

save_replay_info(ReplayInfo = #replay_info{id = Id}) ->
    ets:insert(combat_replay_mgr:replay_info_tab(Id), ReplayInfo),
    %% dets:insert(combat_replay_mgr:replay_info_tab(Id), ReplayInfo#replay_info{a_plist = [], b_plist = [], ext = []}),
    replay_hall_file:save_replay_info(ReplayInfo),
    info({loaded_replay_info, Id}),
    ok.

del_same_replay(true, ARoleId, BRoleId, Type) ->
    L = ets:match_object(replay, #replay{a_rid = ARoleId, b_rid = BRoleId, type = Type, _ = '_'}),
    [cluster_lib:cast(SrvId, combat_replay_mgr, dec_cluster_replay_reference, [{Id, SrvId}]) || #replay{id = {Id, SrvId}} <- L],
    [d_ets_lib:clear_d_ets(replay, Id) || #replay{id = Id} <- L],
    DelIds = [Id || #replay{id = Id} <- L],
    NewList = util:get({type_list, Type}, []) -- DelIds,
    put({type_list, Type}, NewList);
del_same_replay(_IsCluster, ARoleId, BRoleId, Type) ->
    L = ets:match_object(replay, #replay{a_rid = ARoleId, b_rid = BRoleId, combat_type = Type, _ = '_'}),
    [combat_replay_mgr:dec_replay_reference(Id) || #replay{id = Id} <- L],
    [d_ets_lib:clear_d_ets(replay, Id) || #replay{id = Id} <- L],
    DelIds = [Id || #replay{id = Id} <- L],
    NewList = util:get({type_list, Type}, []) -- DelIds,
    put({type_list, Type}, NewList).

%% @doc 统计热门录像
calc_hot_replay(Id) ->
    Replay = #replay_role{list = L} = replay_hall_lib:get_role_replay(?replay_type_hot),
    Map =
    case L of
        [M] -> M;
        [] -> #{}
    end,
    N = maps:get(Id, Map, 0) + 1,
    RandL = maps:get(list, Map, []),
    RandL1 = list_util:add_sort(RandL, {Id, N}, [2], 1),
    RandL2 = lists:sublist(RandL1, 30),
    Map1 = maps:put(Id, N, Map),
    Map2 = maps:put(list, RandL2, Map1),
    NewReplay = Replay#replay_role{list = [Map2]},
    d_ets_lib:save_ets(replay_role, NewReplay).

%% @doc 存入新英雄录像
save_new_partner_replay(ReplayId, APlist, BPlist, Round) ->
    NewBid = video_data:get_const(fresh_hero_id),
    case (have_new_partner(APlist, NewBid) =:= true orelse have_new_partner(BPlist, NewBid) =:= true) andalso Round >= video_data:get_const(nh_hot_round_condition) of
        false ->
            pass;
        _ ->
            Replay = #replay_role{list = L} = replay_hall_lib:get_role_replay(?replay_type_new_partner),
            {NewList, DelList} = list_util:split(30, [ReplayId|L]),
            NewReplay = Replay#replay_role{list = NewList},
            combat_replay_mgr:acc_replay_reference(ReplayId),
            [combat_replay_mgr:dec_replay_reference(ReplayId1) || ReplayId1 <- DelList],
            d_ets_lib:save_ets(replay_role, NewReplay)
    end.

%% @doc 加载类型
load_type() ->
    [do_load_type(Type) || Type <- ?replay_type_list].
do_load_type(Type = ?replay_type_sky_ladder) ->
    Ms = ets:fun2ms(fun(#replay{id = {ReplayId, ASrvId}, type = Type1}) when Type =:= Type1 -> {ReplayId, ASrvId} end),
    L = lists:reverse(lists:sort(ets:select(replay, Ms))),
    set_type_cache_cluster(Type, L);
do_load_type(Type) ->
    Ms = ets:fun2ms(fun(#replay{id = ReplayId, type = Type1}) when Type =:= Type1 -> ReplayId end),
    L = lists:reverse(lists:sort(ets:select(replay, Ms))),
    set_type_cache(Type, L).

add_type(Type, Id) ->
    set_type_cache(Type, [Id | util:get({type_list, Type}, [])]).
set_type_cache(Type, L) ->
    {NewList, DelList} = list_util:split(?replay_num, L),
    [d_ets_lib:clear_d_ets(replay, Id) || Id <- DelList],
    [combat_replay_mgr:dec_replay_reference(Id) || Id <- DelList],
    put({type_list, Type}, NewList).

%% 跨服接口
add_type(Type, Id, SrvId) ->
    set_type_cache_cluster(Type, [{Id, SrvId} | util:get({type_list, Type}, [])]).
set_type_cache_cluster(Type, L) ->
    {NewList, DelList} = list_util:split(?replay_num, L),
    [d_ets_lib:clear_d_ets(replay, {Id, SrvId}) || {Id, SrvId} <- DelList],
    [cluster_lib:cast(SrvId, combat_replay_mgr, dec_cluster_replay_reference, [{Id, SrvId}]) || {Id, SrvId} <- DelList],
    put({type_list, Type}, NewList).

%% @doc 删除录像缓存
set_del_cache_timer(#state{min = Min, max = Max}) when Max - Min > 1000 ->
    case put(del_cache_timer, ?true) of
        undefined when Max - Min > ?replay_info_cache_max2 -> erlang:send_after(1000, self(), del_cache_replay_info);
        undefined when Max - Min > ?replay_info_cache_max -> erlang:send_after(3000, self(), del_cache_replay_info);
        undefined when Max - Min > 3000 -> erlang:send_after(8000, self(), del_cache_replay_info);
        undefined -> erlang:send_after(10000, self(), del_cache_replay_info);
        _ -> skip
    end;
set_del_cache_timer(_) -> pass.
