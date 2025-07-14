%%----------------------------------------------------
%% 公会秘境排行榜
%%
%% @author xxxx@xxx.xxx
%%----------------------------------------------------
-module(guild_secret_area_rank).
-behaviour(gen_server).
-export([
    update_guild_secret_rank/1
    ,get_guild_secret_rank/1
    ,get_guild_secret_dps_list/2
    ,reward_count/2
]).
-export([call_apply/1, apply/1]).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {}).
-include("common.hrl").
-include("guild_secret_area.hrl").
-include("guild.hrl").
-include("role.hrl").
-include("log.hrl").

%% @doc 获取公会秘境排行榜数据
-spec get_guild_secret_rank(tuple()) -> #guild_secret_area_rank{}.
get_guild_secret_rank(Id) ->
    case catch ets:lookup(guild_secret_area_rank, Id) of
        [SA = #guild_secret_area_rank{}] ->
            SA;
        _ ->
            false
    end.

%% @doc 获取公会秘境某一个Boss排行榜
-spec get_guild_secret_dps_list(tuple(), pos_integer()) -> list().
get_guild_secret_dps_list(Id, BossId) ->
    case catch ets:lookup(guild_secret_area_rank, Id) of
        [#guild_secret_area_rank{rank_detail = SecretRankList}] ->
            case guild_secret_area_data:get_pass_id(BossId) of
                PassId when is_integer(PassId) ->
                    case lists:keyfind(PassId, #secret_rank.chapter_id, SecretRankList) of
                        #secret_rank{dps_list = DpsList} ->
                            NewDpsList = lists:keysort(#role_rank.rank, DpsList),
                            NewDpsList;
                        _ ->
                            false
                    end;
                _ ->
                    false
            end;
        _ ->
            false
    end.

%% @doc 更新公会秘境排行榜数据
-spec update_guild_secret_rank(pos_integer()) -> ok.
update_guild_secret_rank(Data) ->
    ets:insert(guild_secret_area_rank, Data),
    dets:insert(guild_secret_area_rank, Data).

%% @doc Boss结算给在线玩家发推送
-spec reward_count(#role{}, {pos_integer(), pos_integer(), pos_integer(), pos_integer()}) -> {ok, #role{}} | ok.
reward_count(Role, {BossId, Rank, KillTime, Flag, PutItemList, EndTime}) ->
    case guild_secret_area_data:get_rank_reward({BossId, Rank}) of
        RewardList when is_list(RewardList) ->
%%            Gain = format:val_to_gain(RewardList, guild_secret_area),
%%            case role_gain:do(Role, Gain) of
%%                {ok, GainRole} ->
                    case guild_secret_area_data:get_boss(BossId) of
                        {_, DoTime, _} ->
                            LastTime = max(0, EndTime - KillTime),
                            UseTime = max(0, DoTime - LastTime),
                            guild_secret_area_lib:push(26808, Role, {Flag, UseTime, PutItemList, RewardList}),
                            ok;
                        _ ->
                            ok
                    end;
%%                    log:log_gain(Gain, Role, GainRole, ?LS("公会秘境奖励"), ?LS("公会秘境Boss结算")),
%%                    {ok, GainRole};
%%                _ ->
%%                    ?ERR("公会秘境结算奖励配置错误"),
%%                    ok
%%            end;
        _ ->
            ok
    end.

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
    dets:open_file(guild_secret_area_rank, [{file, "./dets/guild_secret_area_rank.dets"}, {keypos, #guild_secret_area_rank.id}]),
    ets:new(guild_secret_area_rank, [set, named_table, public, {keypos, #guild_secret_area_rank.id}]),
    load_data(),
    State = #state{},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

%%boss结算 打死Boss 先上榜 (已废弃)
%%handle_call({count_over, Gid, BossId, EndTime, ?true, {in_rank, RoleGid, RoleNumber, RId, Dps, Name, Lev, FaceId, AvatarBid, Power}, PutItemList}, _From, State) ->
%%    do_in_rank(RoleGid, RoleNumber, RId, Dps, Name, Lev, FaceId, AvatarBid, Power),
%%    case guild_secret_area_rank:get_guild_secret_dps_list(Gid, BossId) of
%%        DpsList when is_list(DpsList) ->
%%            case guild_lib:elem(Gid, #guild.members) of
%%                {ok, Members = [_ | _]} ->
%%                    {PidList, IdList} = filtrate_pid(DpsList, Members, [], []),
%%                    [role:apply(async, RolePid, {?MODULE, reward_count, [{BossId, Rank, EndTime, ?true, PutItemList}]}) || {RolePid, Rank} <- PidList],
%%                    reward_count_mail(IdList, BossId);
%%                _ ->
%%                    skip
%%            end;
%%        _ ->
%%            skip
%%    end,
%%    {reply, ok, State};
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

%%给玩家上排行榜
handle_info({in_rank, RoleGid, RoleNumber, RId, Dps, Name, Lev, FaceId, AvatarBid, Power, FaceUpdateTime, FaceFile}, State) ->
    do_in_rank(RoleGid, RoleNumber, RId, Dps, Name, Lev, FaceId, AvatarBid, Power, FaceUpdateTime, FaceFile),
    {noreply, State};
%%开始讨伐Boss
handle_info({crusade, BossId, Gid, Number}, State) ->
    case get_guild_secret_rank(Gid) of
        %%之前排行榜上已有公会信息 清空相同关卡Id的排行榜
        Rank = #guild_secret_area_rank{rank_detail = DetailList} ->
            case guild_secret_area_data:get_pass_id(BossId) of
                PassId when is_integer(PassId) ->
                    SecretRank = #secret_rank{number = Number, chapter_id = PassId, dps_list = []},
                    NewDetailList = lists:keystore(PassId, #secret_rank.chapter_id, DetailList, SecretRank),
                    NewRank = Rank#guild_secret_area_rank{id = Gid, rank_detail = NewDetailList},
                    update_guild_secret_rank(NewRank);
                _ ->
                    ?ERR("公会秘境Boss信息配置错误"),
                    SecretRank = #secret_rank{number = Number, chapter_id = 0, dps_list = []},
                    NewDetailList = lists:keystore(0, #secret_rank.chapter_id, DetailList, SecretRank),
                    Rank = #guild_secret_area_rank{id = Gid, rank_detail = NewDetailList},
                    update_guild_secret_rank(Rank)
            end;
        _ ->
            %%之前排行榜上没有公会信息 初始化排行榜
            case guild_secret_area_data:get_pass_id(BossId) of
                PassId when is_integer(PassId) ->
                    SecretRank = #secret_rank{number = Number, chapter_id = PassId},
                    Rank = #guild_secret_area_rank{id = Gid, rank_detail = [SecretRank]},
                    update_guild_secret_rank(Rank);
                _ ->
                    ?ERR("公会秘境Boss信息配置错误"),
                    SecretRank = #secret_rank{number = Number, chapter_id = 0},
                    Rank = #guild_secret_area_rank{id = Gid, rank_detail = [SecretRank]},
                    update_guild_secret_rank(Rank)
            end
    end,
    {noreply, State};
%%boss结算 Boss超时
handle_info({count_over, Gid, BossId, KillTime, PutItemList, Flag, EndTime}, State) ->
    case guild_secret_area_rank:get_guild_secret_dps_list(Gid, BossId) of
        DpsList when is_list(DpsList) ->
            case guild_lib:elem(Gid, #guild.members) of
                {ok, Members = [_ | _]} ->
                    {PidList, IdList} = filtrate_pid(DpsList, Members, [], []),
                    [role:apply(async, RolePid, {?MODULE, reward_count, [{BossId, Rank, KillTime, Flag, PutItemList, EndTime}]}) || {RolePid, Rank} <- PidList],
                    reward_count_mail(IdList, BossId);
                _ ->
                    skip
            end;
        _ ->
            skip
    end,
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

%%给排行榜增加排名
rank_dps(DpsList) ->
    DpsList1 = lists:reverse(lists:keysort(#role_rank.dps, DpsList)),
    NewDpsList = do_rank_dps(DpsList1, 1, []),
    NewDpsList.
do_rank_dps([], _, DpsList) ->
    DpsList;
do_rank_dps([RoleRank = #role_rank{}| Rest], Rank, DpsList) ->
    do_rank_dps(Rest, Rank + 1, [RoleRank#role_rank{rank = Rank} | DpsList]);
do_rank_dps(_, _, DpsList) ->
    DpsList.

%%筛选出在线的玩家
filtrate_pid([], _, OldPidList, OldIdList) ->
    {OldPidList, OldIdList};
filtrate_pid([#role_rank{r_id = Id, rank = Rank} | Rest], Members, OldPidList, OldIdList) ->
    case lists:keyfind(Id, #guild_member.id, Members) of
        #guild_member{pid = Pid} when is_pid(Pid) ->
            filtrate_pid(Rest, Members, [{Pid, Rank} | OldPidList], [{Id, Rank} | OldIdList]);
        #guild_member{} ->
            filtrate_pid(Rest, Members, OldPidList, [{Id, Rank} | OldIdList]);
        _ ->
            filtrate_pid(Rest, Members, OldPidList, OldIdList)
    end;
filtrate_pid(_, _, OldPidList, OldIdList) ->
    {OldPidList, OldIdList}.

%%boss结算给玩家发邮件
reward_count_mail([], _) ->
    ok;
reward_count_mail([{Id, Rank} | Rest], BossId) ->
    case guild_secret_area_data:get_rank_reward({BossId, Rank}) of
        RewardList when is_list(RewardList) ->
            mail:send(Id, {?T("公会秘境结算排名奖励"), color:msg(?T("尊敬的冒险者，您在本次公会秘境排行榜中获得第~ts名的名次，获得下列的排名奖励！请再接再厉！ヾ（≧∇≦）〃"), [{green, Rank}]), items, RewardList, ?mail_guild_secret_area}),
            reward_count_mail(Rest, BossId);
        _ ->
            reward_count_mail(Rest, BossId)
    end;
reward_count_mail(_, _) ->
    ok.

%%给玩家上榜
do_in_rank(RoleGid, RoleNumber, RId, Dps, Name, Lev, FaceId, AvatarBid, Power, FaceUpdateTime, FaceFile) ->
    case get_guild_secret_rank(RoleGid) of
        Rank = #guild_secret_area_rank{rank_detail = DetailList} ->
            case lists:keyfind(RoleNumber, #secret_rank.number, DetailList) of
                SecretRank = #secret_rank{dps_list = DpsList} ->
                    case lists:keyfind(RId, #role_rank.r_id, DpsList) of
                        RoleRank = #role_rank{dps = OldDps, max_dps = OldMaxDps} ->
                            NewDps = OldDps + Dps,
                            NewMaxDps =
                                case Dps > OldMaxDps of
                                    true ->
                                        Dps;
                                    _ ->
                                        OldMaxDps
                                end,
                            NewRoleRank = RoleRank#role_rank{lev = Lev, face_id = FaceId, avatar_bid = AvatarBid, name = Name, power = Power, dps = NewDps, max_dps = NewMaxDps, face_update_time = FaceUpdateTime, face_file = FaceFile},
                            DpsList1 = lists:keystore(RId, #role_rank.r_id, DpsList, NewRoleRank),
                            NewDpsList = rank_dps(DpsList1),
                            NewSecretRank = SecretRank#secret_rank{dps_list = NewDpsList},
                            NewDetailList = lists:keystore(RoleNumber, #secret_rank.number, DetailList, NewSecretRank),
                            NewRank = Rank#guild_secret_area_rank{rank_detail = NewDetailList},
                            update_guild_secret_rank(NewRank);
                        _ ->
                            DpsList1 = lists:keystore(RId, #role_rank.r_id, DpsList, #role_rank{r_id = RId, lev = Lev, face_id = FaceId, avatar_bid = AvatarBid, name = Name, dps = Dps, max_dps = Dps, power = Power, face_update_time = FaceUpdateTime, face_file = FaceFile}),
                            NewDpsList = rank_dps(DpsList1),
                            NewSecretRank = SecretRank#secret_rank{dps_list = NewDpsList},
                            NewDetailList = lists:keystore(RoleNumber, #secret_rank.number, DetailList, NewSecretRank),
                            NewRank = Rank#guild_secret_area_rank{rank_detail = NewDetailList},
                            update_guild_secret_rank(NewRank)
                    end;
                _ ->
                    ?ERR("公会秘境排行榜数据缺失"),
                    skip
            end;
        _ ->
            ?ERR("公会秘境排行榜数据缺失"),
            skip
    end.

%%初始化
load_data() ->
    %%版本转换
    case dets:first(guild_secret_area_rank) of
        '$end_of_table' ->
            ?INFO("没有数据需要加载"),
            [];
        _ ->
            dets:traverse(guild_secret_area_rank,
                fun(C) ->
                    case guild_secret_area_ver:do_rank(C) of
                        {false, Reason} ->
                            ?ERR("公会秘境排行榜数据转换失败:~w",[Reason]),
                            {done, false};
                        {ok, NewC} ->
                            update_guild_secret_rank(NewC),
                            continue
                    end
                end
            )
    end.