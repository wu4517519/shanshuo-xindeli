%%----------------------------------------------------
%% 勇者夺宝
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(c_holiday_snatch).
-behaviour(gen_server).
-export([info/1, cast/1, call/1, start_link/1]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-export([
    gm_send_mail/0
]).
-include("common.hrl").
-include("holiday_snatch.hrl").

%% @doc 夺宝商城奖励改版补发
gm_send_mail() ->
    List = holiday_snatch_mail_ids:get(),
%%    List = [{{25, <<"dev_1">>}, [{3,60},{38081,1},{1,200000}]}],
    Fun = fun({Id = {_, Sid}, Award}, Acc) ->
        {Assets, Items} = format:split_assets_items(Award),
        Mail = {?T("夺宝商城奖励补发"), ?T("亲爱的冒险者大人：由于您在活动调整前已在夺宝商城中购买了道具，现由于奖励调整，现将未获得的道具补发给您，请注意查收"), Assets, Items, ?T("夺宝商城奖励补发")},
        big_world_lib:cast({big_world, Sid}, mail, local_send, [Id, Mail]),
        [Id | Acc]
          end,
    lists:foldl(Fun, [], List).

%% @doc IFNO信息请求
info(Info) -> ?MODULE ! Info.

%% @doc CAST信息请求
cast(Info) -> gen_server:cast(?MODULE, Info).

%% @doc CALL同步调用
call(Info) ->
    ?CALL(?MODULE, Info).

start_link(ZoneId) when is_integer(ZoneId)->
    case c_holiday_snatch_mgr:get_holiday_snatch(ZoneId) of
        D = #holiday_snatch{} ->
            start_link(D);
        _ ->
            ok
    end;
start_link(Data = #holiday_snatch{zone_id = ZId})->
    LocalName = list_to_atom(lists:concat(["c_holiday_snatch_", ZId])),
    gen_server:start_link({local, LocalName}, ?MODULE, [Data], []).

init([State = #holiday_snatch{zone_id = ZId}]) ->
    ?INFO("[~w] 正在启动...", [?MODULE]),
    process_flag(trap_exit, true),
    %% 保存进程对照
    ets:insert(c_holiday_snatch_pids, {self(), ZId}),
    SList = c_holiday_snatch_lib:get_srvs(ZId),
    %%  case sys_lib:srv_id() == <<"center_7">> of
    %%      false ->
    %%          [big_world_lib:cast(Sid, holiday_snatch_mgr, info, [{update_zone_pid, self(), big_world}]) || Sid <- SList];
    %%      _ ->
    %%          [cluster_lib:cast(Sid, holiday_snatch_mgr, info, [{update_zone_pid, self(), cluster}]) || Sid <- SList]
    %%  end,
    self() ! sync_data,
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

do_set_timer(Info = #holiday_snatch_info{num = Num, pos = Pos, id = Id}) ->
    case holiday_snatch_data:get_limit_num(Id) of
        LimitOpenMin when is_integer(LimitOpenMin) andalso Num >= LimitOpenMin ->
            case erase({award_timer, Pos}) of
                undefined -> ok;
                Timer -> erlang:cancel_timer(Timer)
            end,
            put({award_timer, Pos}, erlang:send_after(30000, self(), {do_award, Pos})),
            Info#holiday_snatch_info{state = ?holiday_snatch_info_state_1, state_time = date:unixtime() + 30};
        _ -> Info
    end.

%% 游戏服有玩家购买
handle_call({sync_role_buy, RoleInfo = #{role_id := RoleId, pos := Pos, num := BuyNum}}, _From, State = #holiday_snatch{info = Info}) ->
    case sys_env:get(c_holiday_snatch_state) of
        {_, _, _, open, _} ->
            case sys_lib:srv_id() == <<"center_7">> of
                false ->
                    case lists:keyfind(Pos, #holiday_snatch_info.pos, Info) of
                        HInfo = #holiday_snatch_info{num = Num, num_list = NumList, rand_list = RandList, id = Id, state = ?holiday_snatch_info_state_0} ->
                            LimitNum = holiday_snatch_data:get_limit_num(Id),
                            NewNum = BuyNum + Num,
                            if
                                NewNum > LimitNum ->
                                    {reply, {false, ?T("超出购买人次")}, State};
                                true ->
                                    LimitRoleNum = holiday_snatch_data:get_role_limit(Id),
                                    OldNumList =
                                    case lists:keyfind(RoleId, 1, NumList) of
                                        {_, _, OldNumListT} ->
                                            OldNumListT;
                                        _ -> []
                                    end,
                                    RoleNum = length(OldNumList),
                                    ?DEBUG("===~w", [{RoleNum, BuyNum, LimitRoleNum}]),
                                    case (RoleNum + BuyNum) > LimitRoleNum of
                                        true -> {reply, {false, ?T("超出个人购买上限")}, State};
                                        _ ->
                                            {RandNums, Others} = list_util:split(BuyNum, RandList),
                                            NNumList = lists:keystore(RoleId, 1, NumList, {RoleId, RoleInfo, RandNums ++ OldNumList}),
                                            NewHInfo = do_set_timer(HInfo#holiday_snatch_info{num = NewNum, num_list = NNumList, rand_list = Others}),
                                            NInfo = lists:keystore(Pos, #holiday_snatch_info.pos, Info, NewHInfo),
                                            NewState = State#holiday_snatch{info = NInfo},
                                            self() ! {sync_status_to_zone_by_zone_one, ?false, NewHInfo#holiday_snatch_info{num_list = [], rand_list = []}},
                                            {reply, {true, RandNums}, NewState}
                                    end
                            end;
                        #holiday_snatch_info{} ->
                            {reply, {false, ?T("该奖池已进入结算期")}, State};
                        _ ->
                            {reply, {false, ?T("参数错误3")}, State}
                    end;
                _ ->
                    ?ERR("严重bug, 夺宝活动有游戏服与非大世界服建立了请求 ~w", [RoleId]),
                    {reply, {false, ?T("跨服连接失败")}, State}
            end;
        _ ->
            {reply, {false, ?T("未到活动开启时间")}, State}
    end;

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

%% 推送增加新日志
handle_info({update_log, FromPid}, State = #holiday_snatch{zone_id = Zid}) ->
    Logs = c_holiday_snatch_lib:get_log(Zid),
    FromPid ! {update_log, Logs},
    {noreply, State};
handle_info({add_new_log, Log}, State = #holiday_snatch{zone_id = Zid}) ->
    SList = c_holiday_snatch_lib:get_srvs(Zid),
    case sys_lib:srv_id() == <<"center_7">> of
        false ->
            [big_world_lib:cast(Sid, holiday_snatch_mgr, info, [{add_new_log, Log}]) || Sid <- SList];
        _ -> ok
    end,
    {noreply, State};

%% 游戏服同步数据
handle_info({sync_data, FromPid}, State = #holiday_snatch{info = Info}) ->
    PushInfo = [HS#holiday_snatch_info{num_list = []}|| HS = #holiday_snatch_info{} <- Info],
    Type = case sys_lib:srv_id() == <<"center_7">> of
               true -> cluster;
               _ -> big_world
           end,
    FromPid ! {sync_status_to_zone_by_zone, ?false, PushInfo, Type, self()},
    {noreply, State};

handle_info(sync_data, State = #holiday_snatch{zone_id = Zid, info = Info}) ->
    PushInfo = [HS#holiday_snatch_info{num_list = [], rand_list = []}|| HS = #holiday_snatch_info{} <- Info],
    SList = c_holiday_snatch_lib:get_srvs(Zid),
    case sys_lib:srv_id() == <<"center_7">> of
        false ->
            [big_world_lib:cast(Sid, holiday_snatch_mgr, info, [{sync_status_to_zone_by_zone, ?false, PushInfo, big_world, self()}]) || Sid <- SList];
        _ ->
            [cluster_lib:cast(Sid, holiday_snatch_mgr, info, [{sync_status_to_zone_by_zone, ?false, PushInfo, cluster, self()}]) || Sid <- SList]
    end,
    {noreply, State};

handle_info(sync_data2, State = #holiday_snatch{zone_id = Zid, info = Info}) ->
    PushInfo = [HS#holiday_snatch_info{num_list = [], rand_list = []}|| HS = #holiday_snatch_info{} <- Info],
    SList = c_holiday_snatch_lib:get_srvs(Zid),
    case sys_lib:srv_id() == <<"center_7">> of
        false ->
            [big_world_lib:cast(Sid, holiday_snatch_mgr, info, [{sync_status_to_zone_by_zone, ?true, PushInfo, big_world, self()}]) || Sid <- SList];
        _ ->
            [cluster_lib:cast(Sid, holiday_snatch_mgr, info, [{sync_status_to_zone_by_zone, ?true, PushInfo, cluster, self()}]) || Sid <- SList]
    end,
    {noreply, State};

handle_info({sync_status_to_zone_by_zone_one, Flag, Info}, State = #holiday_snatch{zone_id = Zid}) ->
    SList = c_holiday_snatch_lib:get_srvs(Zid),
    case sys_lib:srv_id() == <<"center_7">> of
        false ->
            [big_world_lib:cast(Sid, holiday_snatch_mgr, info, [{sync_status_to_zone_by_zone_one, Flag, Info, big_world, self()}]) || Sid <- SList];
        _ ->
            [cluster_lib:cast(Sid, holiday_snatch_mgr, info, [{sync_status_to_zone_by_zone_one, Flag, Info, cluster, self()}]) || Sid <- SList]
    end,
    {noreply, State};

%% 计算中奖玩家 发放奖励后 进入展示阶段
handle_info({do_award, Pos}, State = #holiday_snatch{zone_id = Zid, info = Info}) ->
    case erase({award_timer, Pos}) of
        undefined -> ok;
        Timer -> erlang:cancel_timer(Timer)
    end,
    case lists:keyfind(Pos, #holiday_snatch_info.pos, Info) of
        HInfo = #holiday_snatch_info{id = Id, round = Round, num_list = NumList, state = ?holiday_snatch_info_state_1} ->
            RandList = lists:flatten([Nums || {_, _, Nums} <- NumList]),
            WinNum = list_util:rand(RandList),
            [{RoleId, RoleInfo, JoinNum} | _] = [{RoleIdT, RoleInfoT, length(Nums)} || {RoleIdT, RoleInfoT, Nums} <- NumList, lists:member(WinNum, Nums)],

            Award = holiday_snatch_data:get_award(Id),
            do_win_mail(RoleId, Award, JoinNum),
            do_loss_mail(RoleId, NumList),


            Log = #holiday_snatch_log{
                log_id = {Pos, Round}
                ,win_num = WinNum
                ,win_role_info = RoleInfo
                ,join_num = JoinNum
                ,max_num = holiday_snatch_data:get_limit_num(Id)
                ,time = date:unixtime()
                ,award = Award
                ,award_name = holiday_snatch_data:get_award_name(Id)
            },
            add_log(Zid, Log),

            put({open_new_timer, Pos}, erlang:send_after(180000, self(), {open_new, Pos})),
            NewHInfo = HInfo#holiday_snatch_info{state = ?holiday_snatch_info_state_2, state_time = date:unixtime() + 180, win_num = WinNum, win_role_info = RoleInfo},
            NInfo = lists:keystore(Pos, #holiday_snatch_info.pos, Info, NewHInfo),
            NewState = State#holiday_snatch{info = NInfo},
            self() ! {sync_status_to_zone_by_zone_one, ?false, NewHInfo#holiday_snatch_info{num_list = [], rand_list = []}},
            self() ! {add_new_log, Log},
            {noreply, NewState};
        _ ->
            {noreply, State}
    end;

%% 结束本轮夺宝 进入新一轮
handle_info({open_new, Pos}, State = #holiday_snatch{info = Info}) ->
    case erase({open_new_timer, Pos}) of
        undefined -> ok;
        Timer -> erlang:cancel_timer(Timer)
    end,
    case lists:keyfind(Pos, #holiday_snatch_info.pos, Info) of
        InfoT = #holiday_snatch_info{state = ?holiday_snatch_info_state_2, round = Round} ->
            case sys_env:get(c_holiday_snatch_state) of
                {_, _, _, open, _} ->
                    NewHInfoT = c_holiday_snatch_mgr:init_info(Pos),
                    NewHInfo = NewHInfoT#holiday_snatch_info{round = Round + 1},
                    NInfo = lists:keystore(Pos, #holiday_snatch_info.pos, Info, NewHInfo),
                    NewState = State#holiday_snatch{info = NInfo},
                    self() ! {sync_status_to_zone_by_zone_one, ?true, NewHInfo#holiday_snatch_info{num_list = [], rand_list = []}},
                    {noreply, NewState};
                _ ->
                    NewHInfoT = InfoT#holiday_snatch_info{state = ?holiday_snatch_info_state_3, state_time = 0},
                    NInfo = lists:keystore(Pos, #holiday_snatch_info.pos, Info, NewHInfoT),
                    NewState = State#holiday_snatch{info = NInfo},
                    self() ! {sync_status_to_zone_by_zone_one, ?true, NewHInfoT#holiday_snatch_info{num_list = [], rand_list = []}},
                    {noreply, NewState}
            end;
        _ ->
            {noreply, State}
    end;

%% 本轮时间结束
handle_info(close, State = #holiday_snatch{info = Infos}) ->
    Fun = fun(Info = #holiday_snatch_info{id = Id, num = Num, state = StateT}, Acc) ->
        if
            StateT == ?holiday_snatch_info_state_1 -> [Info | Acc];
            StateT == ?holiday_snatch_info_state_2 -> [Info | Acc];
            true ->
                case holiday_snatch_data:get_limit_min(Id) of
                    LimitNum when is_integer(LimitNum) andalso Num >= LimitNum ->
                        %% 符合参与人数 进入奖励阶段
                        NInfo = do_set_timer(Info),
                        [NInfo | Acc];
                    _ ->
                        do_close_mail(Info),
%%                        NInfo = c_holiday_snatch_mgr:init_info(Pos),
                        NInfo = Info#holiday_snatch_info{state = ?holiday_snatch_info_state_4, state_time = 0},
                        [NInfo | Acc]
                end
        end
    end,
    NInfos = lists:foldl(Fun, [], Infos),
    NewState = State#holiday_snatch{info = NInfos},
    self() ! sync_data,
    {noreply, NewState};

%% 本轮时间开始
handle_info(open, State = #holiday_snatch{info = Infos}) ->
    Fun = fun(Info = #holiday_snatch_info{pos = Pos, round = Round, state = StateT}, Acc) ->
        if
            StateT == ?holiday_snatch_info_state_1 -> [Info | Acc];
            StateT == ?holiday_snatch_info_state_2 -> [Info | Acc];
            StateT == ?holiday_snatch_info_state_0 -> [Info | Acc];
            true ->
                NInfo = c_holiday_snatch_mgr:init_info(Pos),
                [NInfo#holiday_snatch_info{round = Round + 1} | Acc]
        end
    end,
    NInfos = lists:foldl(Fun, [], Infos),
    NewState = State#holiday_snatch{info = NInfos},
    self() ! sync_data2,
    {noreply, NewState};

%% 进程通知关闭
handle_info({stop, Reason}, State) ->
    ?INFO("勇者夺宝组管理进程收到退出消息:~w", [Reason]),
    {stop, Reason, State};

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, State) ->
    ets:insert(c_holiday_snatch_list, State),
    dets:insert(c_holiday_snatch_list, State),
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% 增加日志
add_log(Zid, Log) ->
    OlgLog = c_holiday_snatch_lib:get_log(Zid),
    c_holiday_snatch_mgr:update_ets(c_holiday_snatch_zone_log, {Zid, lists:sublist([Log | OlgLog], 300)}, all).

%% 夺宝未达到人数 邮件返回奖励
do_close_mail(#holiday_snatch_info{id = Id, num_list = L}) ->
    Expend = holiday_snatch_data:get_expend(Id),
    do_close_mail(L, Expend).
do_close_mail([], _Expend) -> ok;
do_close_mail([{RoleId = {_, Sid}, _, BuyNums} | NumList], Expend) ->
    Num = length(BuyNums),
    {Assets, Items} = format:split_assets_items([{Id, NumT * Num} || {Id, NumT} <- Expend]),
    Mail = {?T("勇者夺宝币返还"), ?T("亲爱的冒险者大人，这是夺宝活动中商品未达到最低开奖人次退还的夺宝币，请查收 "), Assets, Items, ?T("勇者夺宝币返还")},
%%    Mail = {?T("勇者夺宝门票返还"), ?T("亲爱的冒险者大人，这是夺宝活动中商品未达到最低开奖人次退还的夺宝门票，请查收"), Assets, Items, ?T("勇者夺宝门票返还")},
    big_world_lib:cast({big_world, Sid}, mail, local_send, [RoleId, Mail]),
    do_close_mail(NumList, Expend).
%% 发送奖励邮件
do_win_mail(RoleId = {_, Sid}, Award, _Num) ->
%%    {Id, Rio} = holiday_snatch_data:get_constant(item_score),
%%    {Assets, Items} = format:split_assets_items(item_lib:merge(Award, [{Id, Num * Rio}])),
    {Assets, Items} = format:split_assets_items(Award),
    Mail = {?T("勇者夺宝活动奖励"), ?T("亲爱的冒险者大人，这是夺宝活动中您夺得的奖励，请查收"), Assets, Items, ?T("勇者夺宝活动奖励")},
    big_world_lib:cast({big_world, Sid}, mail, local_send, [RoleId, Mail]).
do_loss_mail(_RoleId, []) -> ok;
do_loss_mail(RoleId, [{RoleId, _, _} | NumList]) -> do_loss_mail(RoleId, NumList);
do_loss_mail(RoleId, [{RoleIdT = {_, Sid}, _, BuyNums} | NumList]) ->
    Num = length(BuyNums),
    {Id, Rio} = holiday_snatch_data:get_constant(item_score),
    {Assets, Items} = format:split_assets_items([{Id, Num * Rio}]),
    Mail = {?T("勇者夺宝活动积分返还"), ?T("亲爱的冒险者大人，您在夺宝活动中未夺得奖品，这是您的积分奖励！请查收"), Assets, Items, ?T("勇者夺宝活动积分返还")},
    big_world_lib:cast({big_world, Sid}, mail, local_send, [RoleIdT, Mail]),
    do_loss_mail(RoleId, NumList).
