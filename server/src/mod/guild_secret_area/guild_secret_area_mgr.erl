%%----------------------------------------------------
%% 公会秘境管理器
%%
%% @author linguohui
%%----------------------------------------------------
-module(guild_secret_area_mgr).
-behaviour(gen_server).
-export([
    get_guild_secret_boss/1
    ,get_guild_secret/1
    ,update_guild_secret/1
    ,gm_reset_boss/1
    ,gm_change_boss_id/2
    ,gm_count/1
    ,gm_put_into/3
    ,lookup_all_secret/0
    ,gm_put_into_item/3
]).
-export([call_apply/1, apply/1]).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {
    %%定时器结构 {gid, number, ref}
       timer = []                   ::list()
}).
-include("common.hrl").
-include("guild_secret_area.hrl").
-include("guild.hrl").
-include("combat.hrl").
-include("guild_marketplace.hrl").
-include("role.hrl").

%%查询全服公会秘境情况
lookup_all_secret() ->
    AllSecretList = ets:tab2list(guild_secret_area),
    output_message(AllSecretList),
    ok.
output_message([]) ->
    ok;
output_message([#guild_secret_area{id = Gid, boss_list = BossList} | Rest]) ->
    case guild_lib:info(by_id, Gid) of
        {ok, #guild{name = Name, vitality = Vitality, lev = Lev, members_num = Num, members = Members}} ->
            Now = date:unixtime(),
            LastTime = Now - 3 * 86400,
            OnlineMember = length([1 || #guild_member{login_time = LoginTime} <- Members, LoginTime >= LastTime]),
            P = sys_env:get(platform),
            Z = sys_env:get(zone_id),
            ?P("平台:~ts   区号:~w     公会:~ts    公会等级:~w    总人数:~w        活跃人数:~w          BossID列表：~w         活跃度:~w~n", [P, Z, Name, Lev, Num, OnlineMember, BossList, Vitality]),
            output_message(Rest);
        _ ->
            output_message(Rest)
    end.

%%gm放入物品
gm_put_into(_, Time, _) when Time =< 0 ->
    ok;
gm_put_into(BossId, Time, Role = #role{name = Name, guild_bag = #guild_bag{id = Gid}}) ->
    case guild_marketplace:get_guild_marketplace_pid(Gid) of
        {ok, Pid} ->
            case guild_secret_area_data:get_marketplace_reward(BossId) of
                {RewardList, RandRewardList} when is_list(RewardList), is_list(RandRewardList)->
                    RewardNum = ?treasure_item_amount,
                    %%选取宝库随机奖励
                    NewRandRewardList = util:rand_list_n(RandRewardList, 3, RewardNum),
                    %%转换格式
                    {RandItemList, _PutItemList} = make_rand_item_list(NewRandRewardList, [], []),
                    %%固定奖励加随机奖励
                    guild_marketplace:info(Pid, {put_into_market, ?guild_marketplace_board_type_role, Name, RandItemList}),
                    gm_put_into(BossId, Time - 1, Role);
                _ ->
                    ok
            end;
        _ ->
            ok
    end.

%%gm放入物品
gm_put_into_item(BaseId, Num, #role{name = Name, guild_bag = #guild_bag{id = Gid}}) ->
    case guild_marketplace:get_guild_marketplace_pid(Gid) of
        {ok, Pid} ->
            %%转换格式
            {RandItemList, _PutItemList} = make_rand_item_list([{BaseId, Num, 1}], [], []),
            %%固定奖励加随机奖励
            guild_marketplace:info(Pid, {put_into_market, ?guild_marketplace_board_type_role, Name, RandItemList}),
            ok;
        _ ->
            ok
    end.


%%gm命令结算
gm_count(#role{guild_bag = #guild_bag{id = Gid}}) ->
    info({gm_count, Gid}).

%%gm改变难度
gm_change_boss_id(BossId, Role = #role{guild_bag = #guild_bag{id = Gid}}) ->
    case get_guild_secret(Gid) of
        SA =  #guild_secret_area{boss_list = BossList} ->
            PassId = guild_secret_area_data:get_pass_id(BossId),
            SameId = [Id || Id <- BossList, guild_secret_area_data:get_pass_id(Id) =:= PassId],
            NewBossList = BossList -- SameId,
            NewSA = SA#guild_secret_area{boss_list = [BossId | NewBossList]},
            update_guild_secret(NewSA),
            guild_secret_area_lib:push(26800, Role);
        _ ->
            ok
    end.

%%gm重置Boss
gm_reset_boss(Role = #role{guild_bag = #guild_bag{id = Gid}}) ->
    case get_guild_secret(Gid) of
        SA =  #guild_secret_area{} ->
            NewSA = SA#guild_secret_area{boss_detail = #boss_detail{}, last_crusade = 0},
            update_guild_secret(NewSA),
            guild_secret_area_lib:push(26800, Role);
        _ ->
            ok
    end.

%% @doc 获取公会秘境Boss情况
-spec get_guild_secret_boss(pos_integer()) -> #boss_detail{}.
get_guild_secret_boss(Id) ->
    case catch ets:lookup(guild_secret_area, Id) of
        [#guild_secret_area{boss_detail = Boss}] ->
            Boss;
        _ ->
            #boss_detail{}
    end.

%% @doc 获取公会秘境情况
-spec get_guild_secret(pos_integer()) -> #guild_secret_area{}.
get_guild_secret(Id) ->
    case catch ets:lookup(guild_secret_area, Id) of
        [SA = #guild_secret_area{}] ->
            SA;
        _ ->
            #guild_secret_area{}
    end.

%% @doc 更新公会秘境数据
-spec update_guild_secret(pos_integer()) -> ok.
update_guild_secret(Data) ->
    ets:insert(guild_secret_area, Data),
    dets:insert(guild_secret_area, Data).


%% @doc 同步操作处理
call_apply({M, F, A}) ->
    call({apply, M, F, A}).

%% @doc 异步操作处理
apply({M, F, A}) ->
    info({apply, M, F, A}).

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
    %% 公会秘境Boss数据
    dets:open_file(guild_secret_area, [{file, "./dets/guild_secret_area.dets"}, {keypos, #guild_secret_area.id}]),
    ets:new(guild_secret_area, [set, named_table, public, {keypos, #guild_secret_area.id}]),
    load_data(),
    State = #state{},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

%%讨伐boss
handle_call({update_guild_secret, Gid, BossId, LiveTime, LossNum}, _From, State) ->
    GuildSecret = #guild_secret_area{boss_list = BossList, boss_detail = #boss_detail{hp = Hp, count_time = CountTime}, number = Number, last_crusade = LastCrusade} = get_guild_secret(Gid),
    Now = date:unixtime(),
    IsSameDay = date:is_same_day(CountTime, Now),
    LastSecond = date:diff(second, Now, LastCrusade),
    NeedSecond = ?boss_reset_interval,
    {Reply, NewState} =
        case lists:member(BossId, BossList) of
            true when Hp > 0 andalso CountTime =:= 0 ->
                {{false, ?T("讨伐其它Boss中")}, State};
            true when LastSecond < NeedSecond ->
                LastHour = (NeedSecond - LastSecond) div 3600,
                {{false, util:fbin(?T("距离Boss重置还有~w小时"), [LastHour])}, State};
            true when IsSameDay =:= true ->
                {{false, ?T("讨伐已经结束了~，请明天再来吧~")}, State};
            true ->
                %%扣除活跃度
                case guild:apply(sync, Gid, {guild_secret_area_lib, loss_vitality, [LossNum]}) of
                    ok ->
                        NewNumber = Number + 1,
                        NewHp = unit_monster:get_boss_hp_max(BossId),
                        EndTime = Now + LiveTime,
                        BossDetail = #boss_detail{bid = BossId, end_time = EndTime, hp = NewHp, max_hp = NewHp},
                        %%更新Boss讨伐信息
                        NewGuildSecret = GuildSecret#guild_secret_area{boss_detail = BossDetail, number = NewNumber, last_crusade = Now},
                        update_guild_secret(NewGuildSecret),
                        %%设置超时定时器
                        State1 = set_timer(Gid, NewNumber, LiveTime, State),
                        %%更新排行榜
                        guild_secret_area_rank:info({crusade, BossId, Gid, NewNumber}),
                        {{ok, NewNumber, EndTime, Now}, State1};
                    {false, Reason} ->
                        {{false, Reason}, State};
                    _ ->
                        {{false, ?T("公会活跃度扣除失败")}, State}
                end;
            _ ->
                {{false, ?T("不能讨伐该Boss")}, State}
        end,
    {reply, Reply, NewState};

%%判断是否击杀boss
handle_call({kill_boss, RoleGid, RoleNumber, Dps, RId, Name, Lev, FaceId, AvatarBid, Power, FaceUpdateTime, FaceFile}, _From, State) ->
    GuildSecret = #guild_secret_area{number = Number, boss_detail = BossDetail = #boss_detail{hp = Hp, count_time = CountTime}} = get_guild_secret(RoleGid),
    Reply =
        case RoleNumber =:= Number of
            true when CountTime > 0 ->
                {false, ?T("该Boss已结算")};
            true when Hp =:= 0 ->
                %%Boss已死 排行榜当做0点伤害
                guild_secret_area_rank:info({in_rank, RoleGid, RoleNumber, RId, Dps, Name, Lev, FaceId, AvatarBid, Power, FaceUpdateTime, FaceFile}),
                ok;
            true when Dps >= Hp ->
                Now = date:unixtime(),
                NewBossDetail = BossDetail#boss_detail{hp = 0, kill_time = Now},
                NewGuildSecret = GuildSecret#guild_secret_area{boss_detail = NewBossDetail},
                update_guild_secret(NewGuildSecret),
                guild_secret_area_rank:info({in_rank, RoleGid, RoleNumber, RId, Dps, Name, Lev, FaceId, AvatarBid, Power, FaceUpdateTime, FaceFile}),
                ok;
            true ->
                NewBossDetail = BossDetail#boss_detail{hp = Hp - Dps},
                NewGuildSecret = GuildSecret#guild_secret_area{boss_detail = NewBossDetail},
                update_guild_secret(NewGuildSecret),
                guild_secret_area_rank:info({in_rank, RoleGid, RoleNumber, RId, Dps, Name, Lev, FaceId, AvatarBid, Power, FaceUpdateTime, FaceFile}),
                ok;
            _ ->
                {false, ?T("该Boss已经消失")}
        end,
    {reply, Reply, State};

handle_call(Request, From, State) ->
    case catch do_handle_call(Request, From, State) of
        {reply, Reply, NewState} ->
            {reply, Reply, NewState};
        _Reason ->
            ?ERR("消息处理错误, 消息:~w, ~w", [Request, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理[~w]出现异常，需马上上线查看处理"), [Request]), _Reason),
            {reply, {false, ?T("执行出错")}, State}
    end.

handle_cast(_Msg, State) ->
    {noreply, State}.

%%初始化公会秘境boss
handle_info({init, Gid}, State) ->
    NewState = do_init(Gid, State),
    {noreply, NewState};
%%boss超时结算
handle_info({delete_boss, Gid, Number}, State = #state{timer = TimerList}) ->
    GuildSecret = get_guild_secret(Gid),
    NewState =
        case check_delete_boss(Gid, Number, TimerList, GuildSecret) of
            {ok, Ref} ->
                do_count_over(GuildSecret),
                erlang:cancel_timer(Ref),
                NewTimerList = TimerList -- [{Gid, Ref}],
                State1 = State#state{timer = NewTimerList},
                State1;
            _ ->
                State
        end,
    {noreply, NewState};
%%gm命令结算
handle_info({gm_count, Gid}, State) ->
    GuildSecret = get_guild_secret(Gid),
    do_count_over(GuildSecret),
    {noreply, State};
handle_info(Info, State) ->
    case catch do_handle_info(Info, State) of
        {noreply, NewState} ->
            {noreply, NewState};
        _Reason ->
            ?ERR("消息处理错误, 消息:~w, ~w", [Info, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理[~w]出现异常，需马上上线查看处理"), [Info]), _Reason),
            {noreply, State}
    end.


terminate(_Reason, _State) ->
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% 执行同步方法
do_handle_call({apply, M, F, A}, _From, State) ->
    case util:exec_fun(M, F, [State | A]) of
        {ok, Reply, NewState} ->
            {reply, Reply, NewState};
        _Reason ->
            ?ERR("执行方法~w时，返回错误的格式~w", [{M, F}, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理[~w:~w]出现异常，需马上上线查看处理"), [M,F]), _Reason),
            {reply, {false, ?T("执行错误")}, State}
    end;

do_handle_call(_Request, _From, State) ->
    {reply, ok, State}.

%% 执行异步方法
do_handle_info({apply, M, F, A}, State) ->
    case util:exec_fun(M, F, [State | A]) of
        {ok, NewState} ->
            {noreply, NewState};
        _Reason ->
            ?ERR("执行方法~w时，返回错误的格式~w", [{M, F}, _Reason]),
            ?ERR_SEND(?ERR_SEND_TYPE_ERR, ?LS("系统处理异常"), util:fbin(?LS("系统处理[~w:~w]出现异常，需马上上线查看处理"), [M,F]), _Reason),
            {noreply, State}
    end;
do_handle_info(_Info, State) ->
    {noreply, State}.

%%%===================================================================
%%% Internal functions
%%%===================================================================
%%操作初始化公会秘境 和设置boss定时器
do_init([], State) ->
    State;
do_init([#guild{id = Gid} | Rest], State) ->
    NewState = do_init(Gid, State),
    do_init(Rest, NewState);
do_init(Gid, State) when is_tuple(Gid) ->
    NewState =
        case catch ets:lookup(guild_secret_area, Gid) of
            [] ->
                BossList = ?guild_secret_init_boss,
                Data = #guild_secret_area{id = Gid, boss_list = BossList},
                update_guild_secret(Data),
                State;
            _ ->
                init_timer(Gid, State)
        end,
    NewState;
do_init(_, State) ->
    State.

%%设置boss过期定时器
set_timer(Gid, Number, LastTime, State = #state{timer = TimerList}) ->
    Ref = erlang:send_after(LastTime * 1000, self(), {delete_boss, Gid, Number}),
    NewTimerList = lists:keystore(Gid, 1, TimerList, {Gid, Ref}),
    NewState = State#state{timer = NewTimerList},
    NewState.

%%已结算过的Boss不结算
do_count_over(#guild_secret_area{boss_detail = #boss_detail{count_time = CountTime}}) when CountTime > 0 ->
    ok;
%%boss结束结算 (超时)打死了
do_count_over(GuildSecret = #guild_secret_area{id = Gid, boss_list = BossList, fail_boss_list = FailBossList, boss_detail = BossDetail = #boss_detail{hp = Hp, bid = BossId, end_time = EndTime, kill_time = KillTime}}) when Hp =< 0 ->
    %%打死了可以奖励物品放入宝库
    PutItemList = put_into_market(Gid, BossId),
    %%排行榜结算奖励
    guild_secret_area_rank:info({count_over, Gid, BossId, KillTime, PutItemList, ?true, EndTime}),
    %%调整boss难度
    NewBossList = adjust_difficulty(Gid, BossList, BossId),
    %%删去失败过的Boss
    NewFailBossList = delete_fail_boss(FailBossList, BossId),
    NewGuildSecret = GuildSecret#guild_secret_area{boss_detail = BossDetail#boss_detail{count_time = EndTime}, boss_list = NewBossList, fail_boss_list = NewFailBossList},
    update_guild_secret(NewGuildSecret),
    ok;
do_count_over(GuildSecret = #guild_secret_area{id = Gid, boss_list = BossList, fail_boss_list = FailBossList, boss_detail = BossDetail = #boss_detail{bid = BossId, end_time = EndTime}}) ->
    %%排行榜结算奖励
    guild_secret_area_rank:info({count_over, Gid, BossId, EndTime, [], ?false, EndTime}),
    %%调整boss难度
    {NewFailBossList, NewBossList} = adjust_fail_difficulty(Gid, FailBossList, BossList, BossId),
    NewGuildSecret = GuildSecret#guild_secret_area{boss_detail = BossDetail#boss_detail{count_time = EndTime}, boss_list = NewBossList, fail_boss_list = NewFailBossList},
    update_guild_secret(NewGuildSecret),
    ok.

%%boss结束结算 (杀死了Boss)需要先将最后一次的伤害算到排行榜里（已废弃）
%%do_count_over(GuildSecret = #guild_secret_area{id = Gid, boss_list = BossList, fail_boss_list = FailBossList, boss_detail = BossDetail = #boss_detail{bid = BossId, end_time = EndTime}}, ?true,
%%    {in_rank, RoleGid, RoleNumber, RId, Dps, Name, Lev, FaceId, AvatarBid, Power},
%%    PutItemList) ->
%%    case guild_secret_area_rank:call({count_over, Gid, BossId, EndTime, ?true, {in_rank, RoleGid, RoleNumber, RId, Dps, Name, Lev, FaceId, AvatarBid, Power}, PutItemList}) of
%%        ok ->
%%            NewBossList = adjust_difficulty(Gid, BossList, BossId),
%%            NewFailBossList = delete_fail_boss(FailBossList, BossId),
%%            Now = date:unixtime(),
%%            NewGuildSecret = GuildSecret#guild_secret_area{boss_detail = BossDetail#boss_detail{hp = 0, count_time = Now}, boss_list = NewBossList, fail_boss_list = NewFailBossList},
%%            update_guild_secret(NewGuildSecret);
%%        _ ->
%%            ?ERR("公会秘境Boss结算错误"),
%%            NewBossList = adjust_difficulty(Gid, BossList, BossId),
%%            NewFailBossList = delete_fail_boss(FailBossList, BossId),
%%            Now = date:unixtime(),
%%            NewGuildSecret = GuildSecret#guild_secret_area{boss_detail = BossDetail#boss_detail{hp = 0, count_time = Now}, boss_list = NewBossList, fail_boss_list = NewFailBossList},
%%            update_guild_secret(NewGuildSecret)
%%    end,
%%    ok;


%%删掉对应的失败Boss
delete_fail_boss(FailBossList, BossId) ->
    case lists:member(BossId, FailBossList) of
        true ->
            NewFailBossList = lists:delete(BossId, FailBossList),
            NewFailBossList;
        _ ->
            FailBossList
    end.

%%调整失败Boss难度
adjust_fail_difficulty(Gid, FailBossList, BossList, BossId) ->
    case lists:member(BossId, FailBossList) of
        true ->
            %%同个Boss连续失败了两次
            case guild_secret_area_data:get_boss_difficulty(BossId - 1) of
                List when is_list(List) ->
                    BossList1 = lists:delete(BossId, BossList),
                    NewBossList = [BossId - 1 | BossList1],
                    NewFailBossList = lists:delete(BossId, FailBossList),
                    {NewFailBossList, NewBossList};
                _ ->
                    NewFailBossList = lists:delete(BossId, FailBossList),
                    {NewFailBossList, BossList}
            end;
        _ ->
            NewBossList = adjust_difficulty(Gid, BossList, BossId),
            case NewBossList =:= BossList of
                true ->
                    %%失败第一次不做处理 先记录
                    NewFailBossList = [BossId | FailBossList],
                    {NewFailBossList, BossList};
                _ ->
                    {FailBossList, NewBossList}
            end
    end.

%%调整Boss难度
adjust_difficulty(Gid, BossList, BossId) ->
    case guild_secret_area_rank:get_guild_secret_dps_list(Gid, BossId) of
        DpsList when is_list(DpsList) ->
            case guild_lib:elem(Gid, #guild.members) of
                {ok, Members = [_ | _]} ->
                    AllDps = filtrate_dps(BossId, DpsList, Members, 0),
                    case guild_secret_area_data:get_boss_difficulty(BossId) of
                        [{Min, Max}] ->
                            if
                                AllDps =< Min ->
                                    case guild_secret_area_data:get_boss_difficulty(BossId - 1) of
                                        List when is_list(List) ->
                                            BossList1 = lists:delete(BossId, BossList),
                                            NewBossList = [BossId - 1 | BossList1],
                                            NewBossList;
                                        _ ->
                                            BossList
                                    end;
                                AllDps >= Max ->
                                    case guild_secret_area_data:get_boss_difficulty(BossId + 1) of
                                        List when is_list(List) ->
                                            BossList1 = lists:delete(BossId, BossList),
                                            NewBossList = [BossId + 1 | BossList1],
                                            NewBossList;
                                        _ ->
                                            BossList
                                    end;
                                true ->
                                    BossList
                            end;
                        _ ->
                            BossList
                    end;
                _ ->
                    BossList
            end;
        _ ->
            BossList
    end.

%%获取boss一轮击杀最高总伤害量
filtrate_dps(_, _, [], OldAllDps) ->
    OldAllDps;
filtrate_dps(BossId, DpsList, [#guild_member{id = Id, login_time = _LastTime, power = _Power} | Rest], OldAllDps) ->
    case lists:keyfind(Id, #role_rank.r_id, DpsList) of
        #role_rank{dps = AllDps} ->
            NewAllDps = AllDps + OldAllDps,
            filtrate_dps(BossId, DpsList, Rest, NewAllDps);
        _ ->
            filtrate_dps(BossId, DpsList, Rest, OldAllDps)
%%        _ ->
%%            Now = date:unixtime(),
%%            case date:day_diff(Now, LastTime) < 3 of
%%                true ->
%%                    case guild_secret_area_data:get_guild_radio({BossId, Power}) of
%%                        Radio when is_integer(Radio) ->
%%                            NewAllDps = Power * Radio + OldAllDps,
%%                            filtrate_dps(BossId, DpsList, Rest, NewAllDps);
%%                        _ ->
%%                            filtrate_dps(BossId, DpsList, Rest, OldAllDps)
%%                    end;
%%                _ ->
%%                    filtrate_dps(BossId, DpsList, Rest, OldAllDps)
%%            end
    end;
filtrate_dps(_, _, _, OldAllDps) ->
    OldAllDps.

%%系统启动时给过期的Boss做处理和没过期的加定时器
init_timer(Gid, State) ->
    GuildSecret = #guild_secret_area{boss_detail = #boss_detail{bid = BossBid, end_time = EndTime, count_time = CountTime}, number = Number} = get_guild_secret(Gid),
    Now = date:unixtime(),
    case BossBid > 0 of
        true when CountTime > 0 ->
            State;
        true when Now >= EndTime ->
            do_count_over(GuildSecret),
            State;
        true ->
            LastTime = max(0, EndTime - Now),
            NewState = set_timer(Gid, Number, LastTime, State),
            NewState;
        _ ->
            State
    end.

%%检测Boss超时条件
check_delete_boss(Gid, Number, TimerList, #guild_secret_area{number = OldNumber, boss_detail = #boss_detail{end_time = EndTime, count_time = CountTime}}) ->
    Now = date:unixtime(),
    case lists:keyfind(Gid, 1, TimerList) of
        _ when CountTime > 0 ->
            false;
        _ when Number =/= OldNumber ->
            false;
        {Gid, Ref} when is_reference(Ref) andalso Now >= EndTime ->
            {ok, Ref};
        _ ->
            false
    end.

%%杀死Boss放进宝库物品
put_into_market(RoleGid, BossId) ->
    case guild_marketplace:get_guild_marketplace_pid(RoleGid) of
        {ok, Pid} ->
            case guild_secret_area_data:get_marketplace_reward(BossId) of
                {RewardList, RandRewardList} when is_list(RewardList), is_list(RandRewardList)->
                    RewardNum = ?treasure_item_amount,
                    %%选取宝库随机奖励
                    NewRandRewardList = util:rand_list_n(RandRewardList, 3, RewardNum),
                    BossName =
                        case guild_secret_area_data:get_boss_name(BossId) of
                            undefined ->
                                ?T("冰霜巨龙");
                            Name ->
                                Name
                        end,
                    %%转换格式
                    {RandItemList, PutItemList} = make_rand_item_list(NewRandRewardList, [], []),
                    ItemList = make_item_list(RewardList, []),
                    %%固定奖励加随机奖励
                    AllItemList = RandItemList ++ ItemList,
                    guild_marketplace:info(Pid, {put_into_market, ?guild_marketplace_board_type_system_secret, BossName, AllItemList}),
                    %%推送给玩家杀死boss的物品列表
                    AllPutItemList = RewardList ++ PutItemList,
                    AllPutItemList;
                _ ->
                    ?ERR("公会宝库物品配置错误"),
                    []
            end;
        _ ->
            ?ERR("找不到公会宝库"),
            []
    end.

%%转换物品格式
make_rand_item_list([], OldItemList, OldPutItemList) ->
    {OldItemList, OldPutItemList};
make_rand_item_list([{BaseId, Num, _} | Rest], OldItemList, OldPutItemList) ->
    case item:make(BaseId, 0, Num) of
        {ok, [Item]} ->
            make_rand_item_list(Rest, [{Item, Num} | OldItemList], [{BaseId, Num} | OldPutItemList]);
        _ ->
            make_rand_item_list(Rest, OldItemList, OldPutItemList)
    end;
make_rand_item_list(_, OldItemList, OldPutItemList) ->
    {OldItemList, OldPutItemList}.

%%转换物品格式
make_item_list([], OldItemList) ->
    OldItemList;
make_item_list([{BaseId, Num} | Rest], OldItemList) ->
    case item:make(BaseId, 0, Num) of
        {ok, [Item]} ->
            make_item_list(Rest, [{Item, Num} | OldItemList]);
        _ ->
            make_item_list(Rest, OldItemList)
    end;
make_item_list(_, OldItemList) ->
    OldItemList.

%%初始化
load_data() ->
    %%版本转换
    case dets:first(guild_secret_area) of
        '$end_of_table' ->
            ?INFO("没有数据需要加载"),
            [];
        _ ->
            dets:traverse(guild_secret_area,
                fun(C) ->
                    case guild_secret_area_ver:do(C) of
                        {false, Reason} ->
                            ?ERR("公会秘境数据转换失败:~w",[Reason]),
                            {done, false};
                        {ok, NewC} ->
                            update_guild_secret(NewC),
                            continue
                    end
                end
            )
    end.
