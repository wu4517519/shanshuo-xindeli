%%----------------------------------------------------
%% 公会战管理进程 本服
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(guild_war_mgr).
-behaviour(gen_server).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-export([
    get_state/0
    ,get_state_info/0
    ,get_match_info/0
    ,get_war_result/1
]).
-record(state, {state_name = idle, ts = 0, time_out = 0, match_info = [], week = 0}).
-include("common.hrl").
-include("guild_war.hrl").
-include("activity.hrl").
-include("cluster_dynamic_group.hrl").

%% @doc 请求公会战当前状态
-spec get_state() -> atom().
get_state() ->
    case sys_env:get(guild_war_state) of
        {State, _, _, _, _} -> State;
        _ -> idle
    end.

%% @doc 请求公会战当前状态
-spec get_state_info() -> atom().
get_state_info() ->
    case sys_env:get(guild_war_state) of
        {State, Ts, TimeOut, MatchInfo, _} -> {State, Ts, TimeOut, MatchInfo};
        _ -> {idle, 0, 0, []}
    end.

%% @doc 请求公会战匹配信息
-spec get_match_info() -> list().
get_match_info() ->
    case sys_env:get(guild_war_state) of
        {_, _, _, L, _} -> L;
        _ -> []
    end.

%% @doc 获取公会战战斗结果
get_war_result(Gid) ->
    L = get_match_info(),
    case lists:keyfind(Gid, 1, L) of
        {_, _, _, _, _, _,_, _, 0, _} -> 0;
        {_, _, _, _, _, _,_, _, 1, Gid} -> 2;
        {_, _, _, _, _, _,_, _, 1, {0, <<>>}} -> 3;
        {_, _, _, _, _, _,_, _, 1, _} -> 1;
        _ ->
            case lists:keyfind(Gid, 5, L) of
                {_, _, _, _, _, _,_, _, 0, _} -> 0;
                {_, _, _, _, _, _,_, _, 1, Gid} -> 2;
                {_, _, _, _, _, _,_, _, 1, {0, <<>>}} -> 3;
                {_, _, _, _, _, _,_, _, 1, _} -> 1;
                _ -> 0
            end
    end.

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

    %% 报名信息
    dets:open_file(guild_war_sign, [{file, "./dets/guild_war_sign.dets"}, {keypos, #guild_war_sign.gid}, {type, set}]),
    ets:new(guild_war_sign, [set, named_table, public, {keypos, #guild_war_sign.gid}]),
    Fun =
        fun(G) ->
            NewG = #guild_war_sign{defense = Defs} = guild_war_ver:do_ver(G),
            NewDefs = [GRole#guild_war_role{status = 0}||GRole <- Defs],
            guild_war_db:update_ets(guild_war_sign, NewG#guild_war_sign{defense = NewDefs}, ets),
            continue
        end,
    dets:traverse(guild_war_sign, Fun),

    %% 匹配信息
    dets:open_file(guild_war_guild_match, [{file, "./dets/guild_war_guild_match.dets"}, {keypos, 1}, {type, set}]),
    ets:new(guild_war_guild_match, [set, named_table, public, {keypos, 1}]),
    guild_war_db:load(guild_war_guild_match),
    %% 保存战场进程pid
    ets:new(guild_war_zone, [set, named_table, public, {keypos, 1}]),

    {StatName, Ts, TimeOut, MatchInfo, Week} = sys_env:get(guild_war_state, {idle, 0, 0, [], 0}),
    State = #state{state_name = StatName, ts = Ts, time_out = TimeOut, match_info = MatchInfo, week = Week},

    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

save_state(#state{state_name = StateName, ts = Ts, time_out = TimeOut, match_info = L, week = Week}) ->
    sys_env:save(guild_war_state, {StateName, Ts, TimeOut, L, Week}).

%% 连接中央服成功 请求中央服同步数据
handle_info(sync_data, State) ->
    cluster_lib:cast(center, c_guild_war_mgr, info, [{sync_data, self()}]),
    {noreply, State};

%% 角色登录
handle_info({role_ready, _RolePid}, State = #state{ts = Ts, time_out = TimeOut, state_name = match_over}) ->
    activity_global:set_and_push(?activity_guild_war, ?guild_war_ico_state_match, [(Ts+TimeOut) div 1000]),
    {noreply, State};

handle_info({role_ready, _RolePid}, State = #state{ts = Ts, time_out = TimeOut, state_name = open}) ->
    activity_global:set_and_push(?activity_guild_war, ?guild_war_ico_state_open, [(Ts+TimeOut) div 1000]),
    {noreply, State};

%% 同步公会战阶段
handle_info({sync_status_to_zone, StateName = idle, Ts, TimeOut}, State) ->
    ?INFO("同步空闲阶段", []),
    activity_global:set_and_push(?activity_guild_war, ?guild_war_ico_state_idle, [0]),
    NewState = State#state{ts = Ts, state_name = StateName, time_out = TimeOut},
    save_state(NewState),
    role_group:apply(world, {guild_war_lib, get_war_info, []}),
    {noreply, NewState};
handle_info({sync_status_to_zone, StateName = match, Ts, TimeOut}, State = #state{state_name = match}) ->
    case check_open() of
        false ->
            NewState = State#state{ts = Ts, state_name = StateName, time_out = TimeOut},
            save_state(NewState),
            {noreply, NewState};
        _ ->
            ?INFO("同步匹配阶段", []),
            self() ! match_push,
            NewState = State#state{ts = Ts, state_name = StateName, time_out = TimeOut, match_info = []},
            save_state(NewState),
            activity_global:set_and_push(?activity_guild_war, ?guild_war_ico_state_idle, [0]),
            role_group:apply(world, {guild_war_lib, get_war_info, []}),
            {noreply, NewState}
    end;
handle_info({sync_status_to_zone, StateName = match, Ts, TimeOut}, State) ->
    case check_open() of
        false ->
            NewState = State#state{ts = Ts, state_name = StateName, time_out = TimeOut},
            save_state(NewState),
            {noreply, NewState};
        _ ->
            ?INFO("开始进入匹配阶段", []),
            activity_global:set_and_push(?activity_guild_war, ?guild_war_ico_state_idle, [0]),
            guild_war_db:update_ets(guild_war_sign, [], clear),

%%            guild:apply(async, all, {guild_war, sys_match, []}),
%%            erlang:send_after(util:rand(15 * 1000, 25 * 1000), self(), match_push),
            put(guild_war_sys_match_member, {guild_war:get_guild_member_info(), []}),
            info(do_add_match_member_data),

            NewState = State#state{ts = Ts, state_name = StateName, time_out = TimeOut, week = date:day_of_the_week(), match_info = []},
            save_state(NewState),
            role_group:apply(world, {guild_war_lib, get_war_info, []}),
            {noreply, NewState}
    end;
handle_info({sync_status_to_zone, StateName = match_over, Ts, TimeOut}, State = #state{state_name = match_over, match_info = [_ | _]}) ->
    case check_open() of
        false ->
            NewState = State#state{ts = Ts, state_name = StateName, time_out = TimeOut},
            save_state(NewState),
            {noreply, NewState};
        _ ->
            ?INFO("同步匹配结果展示阶段", []),
            NewState = State#state{ts = Ts, state_name = StateName, time_out = TimeOut},
            save_state(NewState),
            activity_global:set_and_push(?activity_guild_war, ?guild_war_ico_state_match, [(Ts+TimeOut) div 1000]),
            role_group:apply(world, {guild_war_lib, get_war_info, []}),
            {noreply, NewState}
    end;
handle_info({sync_status_to_zone, StateName = match_over, Ts, TimeOut}, State = #state{week = Week}) ->
    erlang:send_after(util:rand(1, 20000), self(), {sync_status_to_zone2, StateName, Ts, TimeOut}),
    {noreply, State};
handle_info({sync_status_to_zone2, StateName = match_over, Ts, TimeOut}, State = #state{week = Week}) ->
    case check_open() of
        false ->
            NewState = State#state{ts = Ts, state_name = StateName, time_out = TimeOut},
            save_state(NewState),
            {noreply, NewState};
        _ ->
            ?INFO("开始进入匹配结果展示阶段", []),
            List =
                case get_group_id() of
                    GroupId when GroupId =/= undefined ->
                        case catch cluster_lib:call(center, ets, lookup, [c_guild_war_match_info, GroupId]) of
                            [{_, L}|_] -> L;
                            [] ->
%%                                Guilds2 = lists:reverse(lists:keysort(#guild_war_sign.avg_power, ets:tab2list(guild_war_sign))),
                                Guilds2 = list_util:mkeysort2([{r, #guild_war_sign.lev}, {r, #guild_war_sign.avg_power}], ets:tab2list(guild_war_sign)),
%%                                Fun = fun(G, {Rank, Acc}) ->
%%                                    {Rank + 1, [G#guild_war_sign{rank = Rank} | Acc]}
%%                                      end,
%%                                {_, Guilds3} = lists:foldl(Fun, {1, []}, Guilds2),
                                guild_war:do_match(Guilds2, []);
                            _ -> pass
                        end;
                    _ ->
%%                        Guilds2 = lists:reverse(lists:keysort(#guild_war_sign.avg_power, ets:tab2list(guild_war_sign))),
                        Guilds2 = list_util:mkeysort2([{r, #guild_war_sign.lev}, {r, #guild_war_sign.avg_power}], ets:tab2list(guild_war_sign)),
                        guild_war:do_match(Guilds2, [])
                end,
            case is_list(List) of 
                true ->
                    List2 = [{Gid1, SrvName1, GName1, Rank1, Gid2, SrvName2, GName2, Rank2, 0, {0, <<>>}} || {#guild_war_sign{srv_name = SrvName1, gid = Gid1, gname = GName1, rank = Rank1}, #guild_war_sign{srv_name = SrvName2, gid = Gid2, gname = GName2, rank = Rank2}} <- List],
                    %%            SId = sys_env:get(server_id),

                    List3 = lists:flatten([[G1, G2] || {G1 = #guild_war_sign{gid = {_, SId1}}, G2 = #guild_war_sign{gid = {_, SId2}}} <- List, sys_lib:is_local(SId1) orelse sys_lib:is_local(SId2)]),
                    Fun2 = fun({#guild_war_sign{gid = G1 = {_, SId1}}, #guild_war_sign{gid = G2 = {_, SId2}}}, Acc2) ->
                                   Flag1 = sys_lib:is_local(SId1),
                                   Flag2 = sys_lib:is_local(SId2),
                                   if
                                       Flag1, Flag2 -> [{G1, G2}, {G2, G1} | Acc2];
                                       Flag1 -> [{G1, G2} | Acc2];
                                       Flag2 -> [{G2, G1} | Acc2];
                                       true -> Acc2
                                   end
                           end,
                    List4 = lists:foldl(Fun2, [], List),
                    guild_war_db:update_ets(guild_war_sign, [Temp || Temp = #guild_war_sign{gid = {_, TempSid}} <- List3, not sys_lib:is_local(TempSid)]),
                    guild_war_db:update_ets(guild_war_guild_match, List4, reset_all),

                    activity_global:set_and_push(?activity_guild_war, ?guild_war_ico_state_match, [(Ts+TimeOut) div 1000]),

                    Ms1 = {string, {blue, util:fbin(?T("周~w"), [Week])}},
                    Msg = color:msg(?T("号外号外！~ts公会战的匹配结果已经出来啦，请公会中的勇士们查看，为荣誉和丰厚奖励努力吧！(｀･ω･´)ゞ ~ts"), [Ms1, {href, {?click_type_guild_war, green, [], ?T("【前往查看】")}}]),
                    notice:broadcast(rumor, Msg),

                    NewState = State#state{ts = Ts, state_name = StateName, time_out = TimeOut, match_info = List2},
                    save_state(NewState),
                    role_group:apply(world, {guild_war_lib, get_war_info, []}),
                    {noreply, NewState};
                _ -> 
                    NewState = State#state{ts = Ts, state_name = StateName, time_out = TimeOut},
                    save_state(NewState),
                    {noreply, NewState} 
            end
    end;
handle_info({sync_status_to_zone, StateName = open, Ts, TimeOut}, State = #state{state_name = open, match_info = MatchInfo}) ->
    case check_open() of
        false ->
            ?INFO("同步战斗阶段", []),
            NewState = State#state{ts = Ts, state_name = StateName, time_out = TimeOut},
            save_state(NewState),
            {noreply, NewState};
        _ ->
            ?INFO("同步战斗阶段", []),
            guild_war:do_open(MatchInfo),
            NewState = State#state{ts = Ts, state_name = StateName, time_out = TimeOut},
            save_state(NewState),
            role_group:apply(world, {guild_war_lib, get_war_info, []}),
            {noreply, NewState}
    end;
handle_info({sync_status_to_zone, StateName = open, Ts, TimeOut}, State = #state{match_info = MatchInfo}) ->
    case check_open() of
        false ->
            NewState = State#state{ts = Ts, state_name = StateName, time_out = TimeOut},
            save_state(NewState),
            {noreply, NewState};
        _ ->
            ?INFO("开始进入战斗阶段", []),
            ets:delete_all_objects(guild_war_zone),
            guild_war:do_open(MatchInfo),
            NewState = State#state{ts = Ts, state_name = StateName, time_out = TimeOut},

            Msg = color:msg(?T("公会战已经开始！请参加的公会勇士们开始你们的表演，冲鸭！ヾ(ﾟ∀ﾟ*)ﾉ ~ts"), [{href, {?click_type_guild_war, green, [], ?T("【前往战场】")}}]),
            notice:broadcast(rumor, Msg),

            activity_global:set_and_push(?activity_guild_war, ?guild_war_ico_state_open, [(Ts+TimeOut) div 1000]),

            save_state(NewState),
            role_group:apply(world, {guild_war_lib, get_war_info, []}),
    
            guild:apply(async, all, {guild_handle, apply_update_day_war_time, []}),
    
            {noreply, NewState}
    end;
handle_info({sync_status_to_zone, StateName = finish, Ts, TimeOut}, State = #state{state_name = finish}) ->
    case check_open() of
        false ->
            NewState = State#state{ts = Ts, state_name = StateName, time_out = TimeOut},
            save_state(NewState),
            {noreply, NewState};
        _ ->
            ?INFO("同步结算阶段", []),
            NewState = State#state{ts = Ts, state_name = StateName, time_out = TimeOut},
            save_state(NewState),
            activity_global:set_and_push(?activity_guild_war, ?guild_war_ico_state_idle, [0]),
            role_group:apply(world, {guild_war_lib, get_war_info, []}),
            {noreply, NewState}
    end;
handle_info({sync_status_to_zone, StateName = finish, Ts, TimeOut}, State = #state{match_info = MatchInfo}) ->
    case check_open() of
        false ->
            NewState = State#state{ts = Ts, state_name = StateName, time_out = TimeOut},
            save_state(NewState),
            {noreply, NewState};
        _ ->
            L = ets:tab2list(guild_war_zone),
            [Pid ! {stop, normal}||{_, Pid}<-L],
            Msg = color:msg(?T("本次公会战已结束，参战者请领取宝箱奖励，大家也可前往公会战界面中查看对阵结果，大家辛苦了！(｀･ω･´)ゞ ~ts"), [{href, {?click_type_guild_war, green, [], ?T("【查看结果】")}}]),
            notice:broadcast(rumor, Msg),
            activity_global:set_and_push(?activity_guild_war, ?guild_war_ico_state_idle, [0]),
            NewMatchInfo = do_finish(MatchInfo, []),
            ets:delete_all_objects(guild_war_zone),
            NewState = State#state{ts = Ts, state_name = StateName, time_out = TimeOut, match_info = NewMatchInfo},
            save_state(NewState),
            guild:apply(async, all, {guild_war, guild_war_award, []}),
            guild:apply(async, all, {guild_handle, apply_update_day_war_time, []}),
            role_group:apply(world, {guild_war_lib, get_war_info, []}),
            {noreply, NewState}
    end;

handle_info(do_add_match_member_data, State) ->
    case get(guild_war_sys_match_member) of
        {[{G, []} | L], L2} ->
            case L2 == [] of
                true ->
                    ?ERR("===联盟没有参与人员：~w", [G]);
                _ ->
                    SignG = #guild_war_sign{defense = Defens} = guild_war:do_guild_war_sign(G, L2),
                    GroupId = get_group_id(),
                    case GroupId of
                        undefined -> skip;
                        _  ->
                            %% 减弱中央服压力 发送数据去除联盟成员阵容信息
                            MatchG = SignG#guild_war_sign{defense = [RoleTemp#guild_war_role{defense = []} ||RoleTemp <- Defens]},
                            cluster_lib:cast(center, c_guild_war_mgr, info, [{match_push, {GroupId, [MatchG]}}])
                    end
            end,
            put(guild_war_sys_match_member, {L, []}),
            erlang:send_after(util:rand(3,20), self(), do_add_match_member_data);
        {[{G, [MemId|MemS]} | L], L2} ->
            erlang:send_after(util:rand(10, 600), self(), do_add_match_member_data),
            case guild_war:to_guild_war_role(MemId) of
                GuildRole = #guild_war_role{} ->
                    ?DEBUG("当前机器人数量:~w", [ets:info(role_robot, size)]),
                    put(guild_war_sys_match_member, {[{G, MemS} | L], [GuildRole | L2]});
                _ ->
                    put(guild_war_sys_match_member, {[{G, MemS} | L],  L2})
            end;
        _ ->
            ?INFO("获取信息完成")
            %% info(match_push)
    end,
    {noreply, State};

%% 上传公会信息
handle_info(match_push, State) ->
    %% 未开启跨服的服务器不上传信息 在收到匹配结果信息的时候本服进行匹配
    case get_group_id() of
        undefined -> ok;
        GroupId ->
            List = ets:tab2list(guild_war_sign),
            ?INFO("同步信息到中央服:~w", [length(List)]),
            cluster_lib:cast(center, c_guild_war_mgr, info, [{match_push, {GroupId, List}}])
    end,
    {noreply, State};

%% 重启战场
handle_info(re_open,  State = #state{match_info = MatchInfo}) ->
    L = guild_war:do_open(MatchInfo),
    [Pid ! {stop, normal}||{error, {already_started, Pid}}<-L],
    guild_war:do_open(MatchInfo),
    {noreply, State};

%% 保存玩家布阵信息
handle_info({update_guild_war_role_defs, Gid, Pos, L},  State = #state{}) ->
    case guild_war_db:get_sign(Gid) of
        {ok, G = #guild_war_sign{defense = Defs}} ->
            case lists:keyfind(Pos, #guild_war_role.pos, Defs) of
                OldWarRole = #guild_war_role{defense = []} ->
                    NewDefs = lists:keyreplace(Pos, #guild_war_role.pos, Defs, OldWarRole#guild_war_role{defense = L}),
                    guild_war_db:update_ets(guild_war_sign, G#guild_war_sign{defense = NewDefs}, all);
                _ ->
                    ok
            end;
        _ ->
            ok
    end,
    {noreply, State};

%%%% @doc 广播公会战状态
%%handle_info({broadcast_status, Gid}, State) ->
%%    spawn(fun() -> guild_member:pack_send(Gid, all, 20405, pack_status(Gid, State)) end),
%%    {noreply, State};

handle_info(Info, State) ->
    ?ERR("未处理的消息~w", [Info]),
    {noreply, State}.

terminate(_Reason, _State) ->
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

do_finish([], L) -> L;
do_finish([G = {_Gid1, _, _GName1, _Rank1, _Gid2, _, _, _, 1, _}|Other], L) ->
    do_finish(Other, [G|L]);
do_finish([{Gid1, T1, T2, T3, Gid2, T4, T5, T6, _, _}|Other], L) ->
    {Hp1, StarTime1} =
        case guild_war_db:get_sign(Gid1) of
            {ok, #guild_war_sign{hp = Hp, star_time = StarTime}} ->
                {Hp, StarTime};
            _ ->
                {0, 0}
        end,
    {Hp2, StarTime2} =
        case guild_war_db:get_sign(Gid2) of
            {ok, #guild_war_sign{hp = HpT, star_time = StarTimeT}} ->
                {HpT, StarTimeT};
            _ ->
                {0, 0}
        end,
    Win =
        if
            Hp1>Hp2 -> Gid1;
            Hp2>Hp1 -> Gid2;
            StarTime1<StarTime2 andalso StarTime1=/=0 -> Gid1;
            StarTime2<StarTime1 andalso StarTime2=/=0 -> Gid2;
            true -> {0, <<>>}
        end,
    do_finish(Other, [{Gid1, T1, T2, T3, Gid2, T4, T5, T6, 1, Win}|L]).

check_open() ->
    OpenDay = date:open_srv_day(),
    LimitDay = guild_war_data:get_const(limit_open_time),
    OpenDay>LimitDay.

get_group_id() ->
    case cluster_dynamic_group:group_main_srvid(?cluster_group_type_normal) of
        undefined ->
            case sys_env:get(group_id) of
                GroupIdT when is_integer(GroupIdT) andalso GroupIdT > 0 ->
                    GroupIdT;
                _ ->
                    undefined
            end;
        GroupIdT ->
            GroupIdT
    end.