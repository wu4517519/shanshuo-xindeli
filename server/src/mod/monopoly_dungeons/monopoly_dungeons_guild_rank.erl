%%----------------------------------------------------
%% 圣夜奇境公会排行
%%
%% @author linguohui
%%----------------------------------------------------
-module(monopoly_dungeons_guild_rank).
-behaviour(gen_server).
-export([
    update_monopoly_dungeons_guild_rank/1
    ,get_monopoly_dungeons_guild_rank/1
    ,in_rank/8
    ,push/3
    ,gm_delete/0
    ,merge_convert/1
]).
-export([call_apply/1, apply/1]).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {}).
-include("common.hrl").
-include("monopoly_dungeons.hrl").
-include("holiday.hrl").
-include("role.hrl").
-include("log.hrl").
-include("guild.hrl").
-include("var.hrl").
-include("guild_marketplace.hrl").

%% @doc 合服数据合并
merge_convert(P = #monopoly_dungeons_guild_rank{id = StageId, stage_guild_rank = GuildRank}) ->
    case ets:lookup(monopoly_dungeons_guild_rank, StageId) of
        [P1 = #monopoly_dungeons_guild_rank{stage_guild_rank = OldGuildRank}] ->
            NewP = P1#monopoly_dungeons_guild_rank{stage_guild_rank = OldGuildRank ++ GuildRank},
            ets:insert(monopoly_dungeons_guild_rank, NewP),
            dets:insert(monopoly_dungeons_guild_rank, NewP),
            {ok, NewP};
        _ ->
            ets:insert(monopoly_dungeons_guild_rank, P),
            dets:insert(monopoly_dungeons_guild_rank, P),
            {ok, P}
    end;
merge_convert(P) ->
    {ok, P}.

%% @doc gm删数据
gm_delete() ->
    ets:delete_all_objects(monopoly_dungeons),
    dets:delete_all_objects(monopoly_dungeons),
    delete_all().

%% @doc 更新圣夜奇境公会排行榜数据
-spec update_monopoly_dungeons_guild_rank(pos_integer()) -> ok.
update_monopoly_dungeons_guild_rank(Data) ->
    ets:insert(monopoly_dungeons_guild_rank, Data),
    dets:insert(monopoly_dungeons_guild_rank, Data).

%% @doc 更新圣夜奇境获得过奖励的公会数据
%%-spec update_monopoly_dungeons_guild_rank_reward(pos_integer()) -> ok.
%%update_monopoly_dungeons_guild_rank_reward(Data) ->
%%    ets:insert(monopoly_dungeons_guild_rank_reward, Data),
%%    dets:insert(monopoly_dungeons_guild_rank_reward, Data).

%% @doc 获取圣夜奇境公会排行榜数据
-spec get_monopoly_dungeons_guild_rank(tuple()) -> #monopoly_dungeons_guild_rank{} | false.
get_monopoly_dungeons_guild_rank(Id) ->
    case catch ets:lookup(monopoly_dungeons_guild_rank, Id) of
        [SA = #monopoly_dungeons_guild_rank{}] ->
            SA;
        _ ->
            false
    end.

%% @doc 获取圣夜奇境获得过奖励的公会数据
%%-spec get_monopoly_dungeons_guild_rank_reward(tuple()) -> tuple() | false.
%%get_monopoly_dungeons_guild_rank_reward(Id) ->
%%    case catch ets:lookup(monopoly_dungeons_guild_rank_reward, Id) of
%%        {Id, RewardList} ->
%%            {Id, RewardList};
%%        _ ->
%%            false
%%    end.

%% @doc 推送协议
-spec push(#role{}, pos_integer(), tuple()) -> ok.
push(Role = #role{guild_bag = #guild_bag{id = RoleGid}}, Code = 27503, {StageId, Flag}) ->
    Data =
        case monopoly_dungeons_guild_rank:get_monopoly_dungeons_guild_rank(StageId) of
            #monopoly_dungeons_guild_rank{stage_guild_rank = GuildRank} ->
                ClientList = [{Gid, Name, Dps, Rank, LeaderName, Member, MembersMax, Lev} || {#guild_stage_rank{id = Gid, name = Name, dps = Dps, leader_name = LeaderName, member = Member, members_max = MembersMax, lev = Lev}, Rank} <- rank(GuildRank)],
                RoleClient1 =
                case lists:keyfind(RoleGid, 1, ClientList) of
                    RoleClient when is_tuple(RoleClient) ->
                        RoleClient;
                    _ ->
                        {{0, <<>>}, <<>>, 0, 0, <<>>, 0, 0, 0}
                end,
                case Flag of
                    ?true ->
                        {StageId, ClientList, RoleClient1};
                    _ ->
                        {StageId, lists:sublist(ClientList, 3), RoleClient1}
                end;
            _ ->
                {StageId, [],  {{0, <<>>}, <<>>, 0, 0, <<>>, 0, 0, 0}}

        end,
    role:pack_send(Role, Code, Data),
    ok;
push(_, _, _) ->
    ok.

%% @doc 上榜
-spec in_rank(tuple(), string(), pos_integer(), pos_integer(), string(), pos_integer(), pos_integer(), pos_integer()) -> ok.
in_rank(Gid, GName, StageId, Dps, LeaderName, MembersNum, MembersMax, GLev) ->
    info({in_rank, Gid, GName, StageId, Dps, LeaderName, MembersNum, MembersMax, GLev}),
    ok.

%% @doc 阶段公会排行榜奖励 已废弃
%%-spec stage_rank(#role{}, {pos_integer(), pos_integer(), list()}) -> {ok, #role{}}.
%%stage_rank(Role = #role{m_monopoly_dungeons = MonopolyDungeons = #m_monopoly_dungeons{rank_reward = RankReward}}, {StageId, Rank, RewardList}) ->
%%        case lists:member(StageId, RankReward) of
%%            true ->
%%                {ok, Role};
%%            _ ->
%%                NewMonopolyDungeons = MonopolyDungeons#m_monopoly_dungeons{rank_reward = [StageId | RankReward]},
%%                MonopolyRole = Role#role{m_monopoly_dungeons = NewMonopolyDungeons},
%%                {Assets, Items} = format:split_assets_items(RewardList),
%%                {ok, MailRole} = mail:add(MonopolyRole, {?T("圣夜奇境Boss公会排行榜奖励"), color:msg(?T("亲爱的冒险者大人，您的公会在圣夜奇境活动第~ts阶段Boss结算中获得第~ts名好成绩的奖励，请查收"), [{green, Rank},{green, StageId}]), Assets, Items, ?mail_monopoly_dungeons, ?day_s + date:unixtime()}),
%%                {ok, MailRole}
%%        end.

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
    dets:open_file(monopoly_dungeons_guild_rank, [{file, "./dets/monopoly_dungeons_guild_rank.dets"}, {keypos, #monopoly_dungeons_guild_rank.id}]),
    ets:new(monopoly_dungeons_guild_rank, [set, named_table, public, {keypos, #monopoly_dungeons_guild_rank.id}]),
%%    dets:open_file(monopoly_dungeons_guild_rank_reward, [{file, "./dets/monopoly_dungeons_guild_rank_reward.dets"}, {keypos, 1}]),
%%    ets:new(monopoly_dungeons_guild_rank_reward, [set, named_table, public, {keypos, 1}]),
%%    dets:to_ets(monopoly_dungeons_guild_rank_reward, monopoly_dungeons_guild_rank_reward),
    load_data(),
    State = #state{},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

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

%%重载活动
do_handle_info(reload, State) ->
    {NowCampId, IsReward} = sys_env:get(monopoly_dungeons_guild_rank_camp_id, {0, ?true}),
        case holiday_lib:get_open_holiday([?hd_3040_monopoly, ?hd_93040_monopoly, ?hd_993040_monopoly]) of
            %%在活动期间不做处理
            #holiday{camp_id = NowCampId} ->
                skip;
            %%有新一期活动且上一期活动还没发奖励
            #holiday{camp_id = NewCampId} when IsReward =:= ?false ->
                erlang:send_after(10000, self(), reward_rank_new),
                sys_env:save(monopoly_dungeons_guild_rank_camp_id, {NewCampId, ?false});
            %%有新一期活动
            #holiday{camp_id = NewCampId} ->
                delete_all(),
                sys_env:save(monopoly_dungeons_guild_rank_camp_id, {NewCampId, ?false});
            %%活动结束且没发奖励
            _ when IsReward =:= ?false ->
                erlang:send_after(10000, self(), reward_rank),
                sys_env:save(monopoly_dungeons_guild_rank_camp_id, {0, ?true});
            %%没有活动
            _ ->
                skip
        end,
    {noreply, State};
%%活动结束且没发奖励 发奖励 保留数据
do_handle_info(reward_rank, State) ->
    reward_rank(),
    {noreply, State};
%%有新一期活动且上一期活动还没发奖励 发奖励
do_handle_info(reward_rank_new, State) ->
    reward_rank(),
    delete_all(),
    {noreply, State};
%%上榜
do_handle_info({in_rank, Gid, GName, StageId, Dps, LeaderName, MembersNum, MembersMax, GLev}, State) ->
    Data =
    case get_monopoly_dungeons_guild_rank(StageId) of
        MonopolyGuildRank = #monopoly_dungeons_guild_rank{stage_guild_rank = GuildRank} ->
            NewStageRank =
            case lists:keyfind(Gid, #guild_stage_rank.id, GuildRank) of
                StageRank = #guild_stage_rank{is_reward = ?true} ->
                    StageRank;
                StageRank = #guild_stage_rank{dps = OldDps} ->
                    StageRank1 = StageRank#guild_stage_rank{name = GName, dps = OldDps + Dps, unixtime = date:unixtime()},
                    StageRank1;
                _ ->
                    StageRank = #guild_stage_rank{id = Gid, name = GName, dps = Dps, unixtime = date:unixtime(), leader_name = LeaderName, member = MembersNum, members_max = MembersMax, lev = GLev},
                    StageRank
            end,
            NewGuildRank = lists:keystore(Gid, #guild_stage_rank.id, GuildRank, NewStageRank),
            NewMonopolyGuildRank = MonopolyGuildRank#monopoly_dungeons_guild_rank{stage_guild_rank = NewGuildRank},
            NewMonopolyGuildRank;
        _ ->
            StageRank = #guild_stage_rank{id = Gid, name = GName, dps = Dps, unixtime = date:unixtime(), leader_name = LeaderName, member = MembersNum, members_max = MembersMax, lev = GLev},
            MonopolyGuildRank = #monopoly_dungeons_guild_rank{id = StageId, stage_guild_rank = [StageRank]},
            MonopolyGuildRank
    end,
%%    NewData = reward_stage_rank(Gid, Data),
    update_monopoly_dungeons_guild_rank(Data),
    {noreply, State};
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
%%初始化
load_data() ->
    %%版本转换
    case dets:first(monopoly_dungeons_guild_rank) of
        '$end_of_table' ->
            ?INFO("没有数据需要加载"),
            [];
        _ ->
            dets:traverse(monopoly_dungeons_guild_rank,
                fun(C) ->
                    case monopoly_dungeons_ver:do_rank(C) of
                        {false, Reason} ->
                            ?ERR("圣夜奇境排行榜数据转换失败:~w",[Reason]),
                            {done, false};
                        {ok, NewC} ->
                            update_monopoly_dungeons_guild_rank(NewC),
                            continue
                    end
                end
            )
    end.

%%删除数据
delete_all() ->
    case ets:info(monopoly_dungeons_guild_rank, size) of
        0 ->
            skip;
        _ ->
            ets:delete_all_objects(monopoly_dungeons_guild_rank),
            dets:delete_all_objects(monopoly_dungeons_guild_rank)
    end.

%%奖励公会排行榜
%%reward_stage_rank(Gid, MonopolyRank = #monopoly_dungeons_guild_rank{stage_guild_rank = GuildRank, id = StageId}) ->
%%    NewMonopolyRank =
%%    case lists:keyfind(Gid, #guild_stage_rank.id, GuildRank) of
%%        GRank = #guild_stage_rank{is_reward = ?false, dps = Dps} ->
%%            case monopoly_dungeons_data:get_reward_dps(StageId) of
%%                MaxDps when is_integer(MaxDps), Dps >= MaxDps ->
%%                    RankList = rank(GuildRank),
%%                    {_, Rank} = lists:keyfind(GRank, 1, RankList),
%%                    case monopoly_dungeons_data:get_rank_reward({StageId, Rank}) of
%%                        RewardList when is_list(RewardList) ->
%%                            stage_rank_reward(Gid, StageId, Rank, RewardList),
%%%%                            in_reward_rank(Gid, StageId, Rank, RewardList),
%%                            NewGRank = GRank#guild_stage_rank{is_reward = ?true},
%%                            NewGuildRank = lists:keyreplace(Gid, #guild_stage_rank.id, GuildRank, NewGRank),
%%                            MonopolyRank#monopoly_dungeons_guild_rank{stage_guild_rank = NewGuildRank};
%%                        _ ->
%%                            MonopolyRank
%%                    end;
%%                _ ->
%%                    MonopolyRank
%%            end;
%%        _ ->
%%            MonopolyRank
%%    end,
%%    NewMonopolyRank.

%%给排行榜加排名
rank(GuildRank) ->
    GuildRank1 = util:keys_sort([{asc, #guild_stage_rank.unixtime}, #guild_stage_rank.dps], GuildRank),
    RankList = add_rank(GuildRank1, 1, []),
    RankList.

%%给排行榜加排名
add_rank([], _, OldRankList) ->
    lists:reverse(OldRankList);
add_rank([Data | Rest], Rank, OldRankList) ->
    add_rank(Rest, Rank + 1, [{Data, Rank} | OldRankList]);
add_rank(_, _, OldRankList) ->
    OldRankList.

%%记录已经奖励过的公会的阶段id 排名 奖励列表
%%in_reward_rank(Gid, StageId, Rank, RewardList) ->
%%    case get_monopoly_dungeons_guild_rank_reward(Gid) of
%%        {Gid, DataList} ->
%%            update_monopoly_dungeons_guild_rank_reward({Gid, [{StageId, Rank, RewardList} | DataList]});
%%        _ ->
%%            update_monopoly_dungeons_guild_rank_reward({Gid, {StageId, Rank, RewardList}})
%%    end.

%%活动结束给公会排行榜发结算奖励
reward_rank() ->
    GuildRankList = ets:tab2list(monopoly_dungeons_guild_rank),
    [reward_rank1(StageRank, rank(StageRank), MonopolyRank) || MonopolyRank = #monopoly_dungeons_guild_rank{stage_guild_rank = StageRank} <- GuildRankList].

%%活动结束给每个阶段的公会排行榜发结算奖励
reward_rank1([], _, MonopolyRank) ->
    update_monopoly_dungeons_guild_rank(MonopolyRank);
reward_rank1([GRank = #guild_stage_rank{id = Gid, is_reward = ?false, name = GName} | Rest], RankList, MonopolyRank = #monopoly_dungeons_guild_rank{id = StageId, stage_guild_rank = StageRank}) ->
    {_, Rank} = lists:keyfind(GRank, 1, RankList),
    case monopoly_dungeons_data:get_rank_reward({StageId, Rank}) of
        {RewardList, StageName} when is_list(RewardList) ->
            stage_rank_reward(Gid, StageId, Rank, RewardList, StageName, GName),
%%            in_reward_rank(Gid, StageId, Rank, RewardList),
            NewGRank = GRank#guild_stage_rank{is_reward = ?true},
            NewGuildRank = lists:keyreplace(Gid, #guild_stage_rank.id, StageRank, NewGRank),
            NewMonopolyRank = MonopolyRank#monopoly_dungeons_guild_rank{stage_guild_rank = NewGuildRank},
            reward_rank1(Rest, RankList, NewMonopolyRank);
        _ ->
            reward_rank1(Rest, RankList, MonopolyRank)
    end;
reward_rank1([_ | Rest], RankList, MonopolyRank) ->
    reward_rank1(Rest, RankList, MonopolyRank);
reward_rank1(_, _, MonopolyRank) ->
    update_monopoly_dungeons_guild_rank(MonopolyRank).


%%公会排行榜奖励
stage_rank_reward(Gid, _StageId, Rank, RewardList, StageName, GName) ->
    case guild_marketplace:get_guild_marketplace_pid(Gid) of
        {ok, Pid} ->
            ItemList = make_item_list(RewardList, []),
            guild_marketplace:info(Pid, {put_into_market, ?guild_marketplace_board_type_system_monopoly, StageName, ItemList}),
            case guild_lib:elem(Gid, #guild.members) of
                {ok, Members = [_ | _]} ->
                    Fun1 = fun(#guild_member{id = MemId}) ->
                        Content = util:fbin(?T("亲爱的冒险者大人：\n圣夜奇境活动公会排行奖励已结算，恭喜您的公会「~ts」获得了「~ts」boss挑战公会第~ts名，相关奖励已发放进入公会宝库，请各位冒险者大人前往公会宝库获取。"),
                            [color:string(green, GName), color:string(green, StageName), color:string(green, Rank)]),
                        Mail = {?T("圣夜奇境活动公会排行结算通知"), Content, [], [], "圣夜奇境"},
                        mail:send(MemId, Mail)
                           end,
                    lists:map(Fun1, Members);
                _ ->
                    skip
            end;
        _ ->
            ?ERR("找不到公会宝库"),
            ok
    end.


%%    {CampId, _} = sys_env:get(monopoly_dungeons_guild_rank_camp_id, {0, ?true}),
%%    case guild_lib:elem(Gid, #guild.members) of
%%        {ok, Members = [_ | _]} ->
%%            Fun1 = fun(#guild_member{id = MemId}) ->
%%                {RoleCampId, RoleBossReward, RoleGuildReward} = var:get_role_var(MemId, other, ?var_role_var_monopoly_dungeons, {0, [], []}),
%%                case RoleCampId =:= CampId of
%%                    true ->
%%                        case lists:member(StageId, RoleGuildReward) of
%%                            true ->
%%                                ok;
%%                            _ ->
%%                                {Assets, Items} = format:split_assets_items(RewardList),
%%                                Content = color:msg(?T("亲爱的冒险者大人，您的公会在圣夜奇境活动第~ts阶段Boss结算中获得第~ts名好成绩的奖励，请查收"), [{green, Rank},{green, StageId}]),
%%                                Mail = {?T("圣夜奇境Boss公会排行榜奖励"), Content, Assets, Items, "圣夜奇境"},
%%                                mail:send(MemId, Mail),
%%                                var:set_role_var(MemId, other, ?var_role_var_monopoly_dungeons, {RoleCampId, RoleBossReward, [StageId | RoleGuildReward]})
%%                        end;
%%                    _ ->
%%                        Content = color:msg(?T("亲爱的冒险者大人，您的公会在圣夜奇境活动第~ts阶段Boss结算中获得第~ts名好成绩的奖励，请查收"), [{green, Rank},{green, StageId}]),
%%                        {Assets, Items} = format:split_assets_items(RewardList),
%%                        Mail = {?T("圣夜奇境Boss公会排行榜奖励"), Content, Assets, Items, "圣夜奇境"},
%%                        mail:send(MemId, Mail),
%%                        var:set_role_var(MemId, other, ?var_role_var_monopoly_dungeons, {CampId, [], [StageId]})
%%                end
%%                   end,
%%            lists:map(Fun1, Members);
%%        _ ->
%%            skip
%%    end.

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