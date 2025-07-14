%%----------------------------------------------------
%% 无尽试炼管理模块
%%
%% @author yzq <741287960@qq.com>
%%----------------------------------------------------
-module(endless_mgr).
-behaviour(gen_server).
-export([info/1, cast/1, call/1, start_link/0, update_data/2, gm/0, gm/1, notice_merge_reward/1]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {
    %% 奖励发放定时器
    timer = undefined
}).
-include("common.hrl").
-include("endless.hrl").
-include("rank.hrl").
-include("log.hrl").

gm() -> info(send_reward).

gm(merge_reward) -> info(merge_reward).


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
    %% 伙伴雇佣
    dets:open_file(endless_employ, [{file, "./dets/endless_employ.dets"}, {keypos, #endless_employ.rid}]),
    ets:new(endless_employ, [set,named_table, public, {keypos, #endless_employ.rid}]),
    dets:to_ets(endless_employ, endless_employ),
    dets:open_file(endless_employ_point, [{file, "./dets/endless_employ_point.dets"}, {keypos, 1}]),
    ets:new(endless_employ_point, [set,named_table, public, {keypos, 1}]),
    dets:to_ets(endless_employ_point, endless_employ_point),
    Ref = erlang:send_after(date:next_diff(0, 0, 0) * 1000 + util:rand(1, 3000), ?MODULE, send_reward),
    State = #state{timer = Ref},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info(send_reward, State = #state{timer = Timer}) ->
    cancel_timer(Timer),
    RewardRoleList = get_type_idx([?rank_endless_round, ?rank_endless_water_round, ?rank_endless_fire_round, ?rank_endless_wind_round, ?rank_endless_light_dark_round], []),
    send_rank_reward(RewardRoleList),
    ets:delete_all_objects(endless_employ),
    dets:delete_all_objects(endless_employ),
    ets:delete_all_objects(endless_employ_point),
    dets:delete_all_objects(endless_employ_point),
    Ref = erlang:send_after(date:next_diff(0, 0, 0) * 1000 + util:rand(1, 3000), ?MODULE, send_reward),
    {noreply, State#state{timer = Ref}};
handle_info(merge_reward, State) ->
    ?INFO("合服结算无尽排行榜"),
    RewardRoleList = get_type_idx([?rank_endless_round, ?rank_endless_water_round, ?rank_endless_fire_round, ?rank_endless_wind_round, ?rank_endless_light_dark_round], []),
    send_merge_reward(RewardRoleList),
    save_clear([?rank_endless_round, ?rank_endless_water_round, ?rank_endless_fire_round, ?rank_endless_wind_round, ?rank_endless_light_dark_round]),
    {noreply, State};
handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    dets:insert(endless_employ, ets:tab2list(endless_employ)),
    dets:insert(endless_employ_point, ets:tab2list(endless_employ_point)),
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

send_rank_reward([]) ->
    ok;
send_rank_reward([{Rid, Idx, _UpdateTime, Type} | Rest]) ->
    case endless_data:rank_reward({Type, Idx}) of
        Cfg when is_list(Cfg), Type =:= ?endless_type_old ->
            mail:send(Rid, {?T("综合试炼排行榜每日结算奖励"), color:msg(?T("尊敬的冒险者，您今日在综合试炼排行榜中获得了~ts名的的优异成绩！请收下这份充满荣耀的奖励！干杯！ (＾ ワ＾)つロ"), [{green, Idx}]), items, Cfg, ?mail_remark_endless}),
            send_rank_reward(Rest);
        Cfg when is_list(Cfg), Type =:= ?endless_type_water ->
            mail:send(Rid, {?T("水系试炼排行榜每日结算奖励"), color:msg(?T("尊敬的冒险者，您今日在水系试炼排行榜中获得了~ts名的的优异成绩！请收下这份充满荣耀的奖励！干杯！ (＾ ワ＾)つロ"), [{green, Idx}]), items, Cfg, ?mail_remark_endless}),
            send_rank_reward(Rest);
        Cfg when is_list(Cfg), Type =:= ?endless_type_fire ->
            mail:send(Rid, {?T("火系试炼排行榜每日结算奖励"), color:msg(?T("尊敬的冒险者，您今日在火系试炼排行榜中获得了~ts名的的优异成绩！请收下这份充满荣耀的奖励！干杯！ (＾ ワ＾)つロ"), [{green, Idx}]), items, Cfg, ?mail_remark_endless}),
            send_rank_reward(Rest);
        Cfg when is_list(Cfg), Type =:= ?endless_type_wind ->
            mail:send(Rid, {?T("风系试炼排行榜每日结算奖励"), color:msg(?T("尊敬的冒险者，您今日在风系试炼排行榜中获得了~ts名的的优异成绩！请收下这份充满荣耀的奖励！干杯！ (＾ ワ＾)つロ"), [{green, Idx}]), items, Cfg, ?mail_remark_endless}),
            send_rank_reward(Rest);
        Cfg when is_list(Cfg), Type =:= ?endless_type_light_dark ->
            mail:send(Rid, {?T("光暗试炼排行榜每日结算奖励"), color:msg(?T("尊敬的冒险者，您今日在光暗试炼排行榜中获得了~ts名的的优异成绩！请收下这份充满荣耀的奖励！干杯！ (＾ ワ＾)つロ"), [{green, Idx}]), items, Cfg, ?mail_remark_endless}),
            send_rank_reward(Rest);
        Undef ->
            ?ERR("未知的无尽排行奖励id:~w, Idx:~w, Undef:~w， type:~w", [Rid, Idx, Undef, Type]),
            ok
    end.

send_merge_reward([]) ->
    ok;
send_merge_reward([{Rid, Idx, _UpdateTime, Type} | Rest]) ->
    case endless_data:rank_reward({Type, Idx}) of
        Cfg when is_list(Cfg), Type =:= ?endless_type_old->
            mail:send(Rid, {?T("综合试炼排行榜合服提前结算奖励"), color:msg(?T("尊敬的冒险者，您今日在综合试炼排行榜中获得了~ts名的的优异成绩！由于进行合服操作，提前发放奖励，请查收！"), [{green, Idx}]), items, Cfg, ?mail_remark_endless}),
            send_merge_reward(Rest);
        Cfg when is_list(Cfg), Type =:= ?endless_type_water->
            mail:send(Rid, {?T("水系试炼排行榜合服提前结算奖励"), color:msg(?T("尊敬的冒险者，您今日在水系试炼排行榜中获得了~ts名的的优异成绩！由于进行合服操作，提前发放奖励，请查收！"), [{green, Idx}]), items, Cfg, ?mail_remark_endless}),
            send_merge_reward(Rest);
        Cfg when is_list(Cfg), Type =:= ?endless_type_fire->
            mail:send(Rid, {?T("火系试炼排行榜合服提前结算奖励"), color:msg(?T("尊敬的冒险者，您今日在火系试炼排行榜中获得了~ts名的的优异成绩！由于进行合服操作，提前发放奖励，请查收！"), [{green, Idx}]), items, Cfg, ?mail_remark_endless}),
            send_merge_reward(Rest);
        Cfg when is_list(Cfg), Type =:= ?endless_type_wind->
            mail:send(Rid, {?T("风系试炼排行榜合服提前结算奖励"), color:msg(?T("尊敬的冒险者，您今日在风系试炼排行榜中获得了~ts名的的优异成绩！由于进行合服操作，提前发放奖励，请查收！"), [{green, Idx}]), items, Cfg, ?mail_remark_endless}),
            send_merge_reward(Rest);
        Cfg when is_list(Cfg), Type =:= ?endless_type_light_dark->
            mail:send(Rid, {?T("光暗试炼排行榜合服提前结算奖励"), color:msg(?T("尊敬的冒险者，您今日在光暗试炼排行榜中获得了~ts名的的优异成绩！由于进行合服操作，提前发放奖励，请查收！"), [{green, Idx}]), items, Cfg, ?mail_remark_endless}),
            send_merge_reward(Rest);
        Undef ->
            ?ERR("未知的无尽排行奖励id:~w, Idx:~w, Undef:~w， type:~w", [Rid, Idx, Undef, Type]),
            ok
    end.

%% @doc 更新数据
-spec update_data(Data :: [tuple()] | tuple(), Type :: employ | point) -> ok.
update_data(Data, employ) ->
    ets:insert(endless_employ, Data),
    dets:insert(endless_employ, Data),
    ok;
update_data(Data, point) ->
    ets:insert(endless_employ_point, Data),
    dets:insert(endless_employ_point, Data),
    ok.

%% @doc 取消定时器
cancel_timer(Ref) when is_reference(Ref) ->
        catch erlang:cancel_timer(Ref),
    ok;
cancel_timer(_Ref) ->
    ok.

%% 合服提前结算
notice_merge_reward(_Args) ->
    endless_mgr:info(merge_reward),
    ok.

%%筛选出可以获得奖励的玩家
get_type_idx([], RewardRoleList) ->
    RewardRoleList;
get_type_idx([RankType | Rest], []) ->
    #rank{list = List} = rank_mgr:lookup(RankType),
    EndLessType = get_end_less_type(RankType),
    RewardRoleList = [{Rid, Idx, UpdateTime, EndLessType} || #rank_rc{id = Rid, idx = Idx, time = UpdateTime} <- List],
    get_type_idx(Rest, RewardRoleList);
get_type_idx([RankType | Rest], RewardRoleList) ->
    #rank{list = List} = rank_mgr:lookup(RankType),
    NewRewardRoleList = exchange_role_list(List, RewardRoleList, RankType),
    get_type_idx(Rest, NewRewardRoleList).

%%5个排行榜中有重复出现的玩家取最近上榜的那个
exchange_role_list([], RewardRoleList, _RankType) ->
    RewardRoleList;
exchange_role_list([#rank_rc{id = Id, idx = Idx, time = UpdateTime} | Rest], RewardRoleList, RankType) ->
    case lists:keyfind(Id, 1, RewardRoleList) of
        {Id, _OldIdx, OldUpdateTime, _OldEndLessType} when UpdateTime > OldUpdateTime ->
            EndLessType = get_end_less_type(RankType),
            NewRewardRoleList = lists:keyreplace(Id, 1, RewardRoleList, {Id, Idx, UpdateTime, EndLessType}),
            exchange_role_list(Rest, NewRewardRoleList, RankType);
        {Id, _OldIdx, _OldUpdateTime, _OldEndLessType} ->
            exchange_role_list(Rest, RewardRoleList, RankType);
        _ ->
            EndLessType = get_end_less_type(RankType),
            exchange_role_list(Rest, [{Id, Idx, UpdateTime, EndLessType} | RewardRoleList], RankType)
    end.

%%排行榜和无尽类型的转换
get_end_less_type(?rank_endless_round) ->
    ?endless_type_old;
get_end_less_type(?rank_endless_water_round) ->
    ?endless_type_water;
get_end_less_type(?rank_endless_fire_round) ->
    ?endless_type_fire;
get_end_less_type(?rank_endless_wind_round) ->
    ?endless_type_wind;
get_end_less_type(?rank_endless_light_dark_round) ->
    ?endless_type_light_dark.

%%合服清掉排行榜
save_clear([]) ->
    ok;
save_clear([Type | Rest]) ->
    log_rank:save(Type),
    rank_mgr:clear(Type),
    save_clear(Rest).