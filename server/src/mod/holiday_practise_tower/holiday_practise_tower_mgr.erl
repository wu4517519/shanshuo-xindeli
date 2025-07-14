%%----------------------------------------------------
%% 英灵武神殿排行榜管理器
%%
%% @author linguohui<576623536@qq.com>
%%----------------------------------------------------
-module(holiday_practise_tower_mgr).
-behaviour(gen_server).
-export([call_apply/1, apply/1]).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-export([update_practise_tower_rank/1, get_practise_tower_rank/0, get_practise_tower/0]).
-include("common.hrl").
-include("holiday_practise_tower.hrl").
-include("holiday.hrl").

%% @doc 更新英灵武神殿排行榜数据
-spec update_practise_tower_rank(pos_integer()) -> ok.
update_practise_tower_rank(Data) ->
    ets:insert(holiday_practise_tower_rank, Data),
    dets:insert(holiday_practise_tower_rank, Data).

%% @doc 获取英灵武神殿排行榜数据
-spec get_practise_tower_rank() -> list() | false.
get_practise_tower_rank() ->
    case catch ets:lookup(holiday_practise_tower_rank, {sys_env:get(platform), sys_env:get(zone_id)}) of
        [#holiday_practise_tower_rank{rank_list = RankList}] ->
            RankList;
        _ ->
            false
    end.

%% @doc 获取英灵武神殿排行榜数据
-spec get_practise_tower() -> list() | false.
get_practise_tower() ->
    case catch ets:lookup(holiday_practise_tower_rank, {sys_env:get(platform), sys_env:get(zone_id)}) of
        [P = #holiday_practise_tower_rank{}] ->
            P;
        _ ->
            false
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
    dets:open_file(holiday_practise_tower_rank, [{file, "./dets/holiday_practise_tower_rank.dets"}, {keypos, #holiday_practise_tower_rank.platform_zone}]),
    ets:new(holiday_practise_tower_rank, [set, named_table, public, {keypos, #holiday_practise_tower_rank.platform_zone}]),
    load_data(),
    State =
        case get_practise_tower() of
            PractiseRank = #holiday_practise_tower_rank{} ->
                PractiseRank;
            _ ->
                #holiday_practise_tower_rank{platform_zone = {sys_env:get(platform), sys_env:get(zone_id)}}
        end,
    update_practise_tower_rank(State),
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

%% 检查活动状态
do_handle_info(check_status, PractiseRank = #holiday_practise_tower_rank{camp_id = CampId, rank_list = OldRankList}) ->
    NewPractiseRank =
        case holiday_lib:get_open_holiday([?hd_3053_func_practise_tower, ?hd_93053_func_practise_tower, ?hd_993053_func_practise_tower]) of
            %%在活动期间不做处理
            #holiday{camp_id = CampId} ->
                PractiseRank;
            %%有新一期活动且上一期活动还没发奖励
            #holiday{camp_id = NewCampId} when CampId > 0 ->
                do_rank_reward(OldRankList),
                PractiseRank#holiday_practise_tower_rank{camp_id = NewCampId, rank_list = [], old_rank_list = OldRankList};
            %%有新一期活动
            #holiday{camp_id = NewCampId} ->
                PractiseRank#holiday_practise_tower_rank{camp_id = NewCampId, rank_list = []};
            %%活动结束且没发奖励
            _ when CampId > 0 ->
                do_rank_reward(OldRankList),
                PractiseRank#holiday_practise_tower_rank{camp_id = 0, rank_list = [], old_rank_list = OldRankList};
            %%没有活动
            _ ->
                PractiseRank
        end,
    update_practise_tower_rank(NewPractiseRank),
    {noreply, NewPractiseRank};
%%给玩家上排行榜
do_handle_info({in_rank, Rank = #practise_role_rank{id = RoleId}}, PractiseRank = #holiday_practise_tower_rank{camp_id = CampId, rank_list = RankList}) ->
    NewPractiseRank =
        case holiday_lib:get_open_holiday([?hd_3053_func_practise_tower, ?hd_93053_func_practise_tower, ?hd_993053_func_practise_tower]) of
            #holiday{camp_id = CampId} ->
                NewRankList = do_in_rank(Rank, RankList),
                PractiseRank#holiday_practise_tower_rank{rank_list = NewRankList};
            _ ->
                PractiseRank
        end,
    update_practise_tower_rank(NewPractiseRank),
    role_lib:cast(by_id, RoleId, {holiday_practise_tower_lib, push, [29100]}),
    {noreply, NewPractiseRank};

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
    case dets:first(holiday_practise_tower_rank) of
        '$end_of_table' ->
            ?INFO("没有数据需要加载"),
            [];
        _ ->
            dets:traverse(holiday_practise_tower_rank,
                fun(C) ->
                    case holiday_practise_tower_ver:do_rank(C) of
                        {false, Reason} ->
                            ?ERR("英灵武神殿排行榜数据转换失败:~w",[Reason]),
                            {done, false};
                        {ok, NewC} ->
                            update_practise_tower_rank(NewC),
                            continue
                    end
                end
            )
    end.

%%发放排行榜奖励
do_rank_reward([]) ->
    ok;
do_rank_reward([#practise_role_rank{id = Id, rank = Rank, video_id = OldVideoId} | Rest]) ->
    combat_replay_mgr:dec_replay_reference(OldVideoId),
    case holiday_practise_tower_data:get_reward_rank(Rank) of
        Items when is_list(Items) ->
            {MailAssets, MailItems} = format:split_assets_items(Items),
            Content = util:fbin(?T("亲爱的冒险者大人：\n         恭喜您在武神殿活动中获得第~ts名，这是您的奖励，请查收。"), [color:string(green, Rank)]),
            mail:send(Id, {?T("武神殿活动排行结算通知"), Content, MailAssets, MailItems, "武神殿"});
        _ ->
            ?ERR("英灵武神殿奖励失败玩家id:~ts 排名:~w", [Id, Rank]),
            ok
    end,
    do_rank_reward(Rest).

%%上榜
do_in_rank(Rank = #practise_role_rank{id = RoleId, val = NowVal, video_id = VideoId}, RankList) ->
    NewRankList =
        case lists:keyfind(RoleId, #practise_role_rank.id, RankList) of
            %%已在榜上 关卡数刷新
            #practise_role_rank{val = OldVal, video_id = OldVideoId} when NowVal > OldVal ->
                combat_replay_mgr:dec_replay_reference(OldVideoId),
                combat_replay_mgr:acc_replay_reference(VideoId),
                RankList1 = lists:keyreplace(RoleId, #practise_role_rank.id, RankList, Rank),
                RankList2 = util:keys_sort([#practise_role_rank.power, {asc, #practise_role_rank.unixtime}, #practise_role_rank.val], RankList1),
                MaxNum = ?holiday_practise_tower_max_rank,
                RankList3 = reset_rank(RankList2, 1, MaxNum, []),
                RankList3;
            %%排行榜上已有数据 并且关卡数小于等于榜上的值 正常不会走到这里
            #practise_role_rank{video_id = OldVideoId} ->
                combat_replay_mgr:dec_replay_reference(OldVideoId),
                combat_replay_mgr:acc_replay_reference(VideoId),
                RankList1 = lists:keyreplace(RoleId, #practise_role_rank.id, RankList, Rank),
                RankList2 = util:keys_sort([#practise_role_rank.power, {asc, #practise_role_rank.unixtime}, #practise_role_rank.val], RankList1),
                MaxNum = ?holiday_practise_tower_max_rank,
                RankList3 = reset_rank(RankList2, 1, MaxNum, []),
                ?ERR("英灵武神殿排行榜上榜异常玩家:~ts id:~w 关卡:~w", [Rank#practise_role_rank.name, RoleId, NowVal]),
                RankList3;
            %%第一次上榜
            _ when NowVal > 0 ->
                combat_replay_mgr:acc_replay_reference(VideoId),
                RankList1 = [Rank | RankList],
                RankList2 = util:keys_sort([#practise_role_rank.power, {asc, #practise_role_rank.unixtime}, #practise_role_rank.val], RankList1),
                MaxNum = ?holiday_practise_tower_max_rank,
                RankList3 = reset_rank(RankList2, 1, MaxNum, []),
                RankList3;
            %%排行榜上没有 并且关卡数相同 正常不会走这里
            _ ->
                ?ERR("英灵武神殿排行榜上榜异常玩家:~ts id:~w 关卡:~w", [Rank#practise_role_rank.name, RoleId, NowVal]),
                RankList
        end,
    NewRankList.

%%给排行榜重新排名
reset_rank(_, Rank, MaxNum, RankList) when Rank > MaxNum ->
    RankList;
reset_rank([], _Rank, _MaxNum, RankList) ->
    RankList;
reset_rank([P = #practise_role_rank{} | Rest], Rank, MaxNum, RankList) ->
    NewP = P#practise_role_rank{rank = Rank},
    reset_rank(Rest, Rank + 1, MaxNum, [NewP | RankList]).



