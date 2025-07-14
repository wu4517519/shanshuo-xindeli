%%----------------------------------------------------
%% 公会宝库
%%
%% @author linguohui
%%----------------------------------------------------
-module(guild_marketplace).
-behaviour(gen_server).
-export([
    update_data/2
    ,get_guild_marketplace/1
    ,get_guild_marketplace_pid/1
    ,push/3
    ,init_marketplace/1
]).
-export([info/2, cast/2, call/2, start_link/1]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-include("common.hrl").
-include("guild_marketplace.hrl").
-include("item.hrl").
-include("guild.hrl").
-include("role.hrl").
-include("var.hrl").

%% @doc 保存公会宝库数据
-spec update_data(#guild_marketplace{}, ets|dets|all) -> ok.
update_data(G, ets) when is_record(G, guild_marketplace) ->
    ets:insert(guild_marketplace, G);
update_data(G, dets) when is_record(G, guild_marketplace) ->
    dets:insert(guild_marketplace, G);
update_data(G, all) when is_record(G, guild_marketplace) ->
    ets:insert(guild_marketplace, G),
    dets:insert(guild_marketplace, G);
update_data(_, _) ->
    ok.

%% @doc 启动公会宝库进程
-spec init_marketplace(tuple()) -> ok.
init_marketplace(Gid) ->
    case catch ets:lookup(guild_marketplace, Gid) of
        [] ->
            NewData = #guild_marketplace{id = Gid},
            update_data(NewData, all),
            start_link(NewData);
        [GuildMarketPlace = #guild_marketplace{}] ->
            start_link(GuildMarketPlace);
        _ ->
            ok
    end,
    ok.

%% @doc 获取公会宝库信息
-spec get_guild_marketplace(pos_integer()) -> #guild_marketplace{} | false.
get_guild_marketplace(Gid) ->
    case catch ets:lookup(guild_marketplace, Gid) of
        [GM = #guild_marketplace{}] ->
            GM;
        _ ->
            false
    end.

%% @doc 获取公会宝库信息
-spec get_guild_marketplace_pid(pos_integer()) -> {ok, pid()} | false.
get_guild_marketplace_pid(Gid) ->
    case catch ets:lookup(guild_marketplace_pids, Gid) of
        [{Gid, Pid}] ->
            {ok, Pid};
        _ ->
            false
    end.

%% @doc 推送相关协议
-spec push(#role{}, pos_integer(), list()) -> ok.
push(Role, 26904, NoticeList) ->
    NewNoticeList = guild_marketplace_lib:screen_item(NoticeList, []),
    guild_marketplace_lib:push(26903, Role),
    role:pack_send(26904, {NewNoticeList}),
    ok;
push(Role, 26905, NoticeList) ->
    NewNoticeList = screen_end_time(NoticeList, []),
    guild_marketplace_lib:push(26903, Role),
    DayLimit = var:get_var(Role, day, ?var_day_guild_marketplace_buy, []),
    role:pack_send(26905, {NewNoticeList, DayLimit}),
    ok;
push(Role, 26906, NoticeList) ->
    guild_marketplace_lib:push(26903, Role),
    DayLimit = var:get_var(Role, day, ?var_day_guild_marketplace_buy, []),
    role:pack_send(26906, {NoticeList, DayLimit}),
    ok;
push(_, _, _) ->
    ok.

%% @doc IFNO信息请求
info(Pid, Info) when is_pid(Pid) ->
    Pid ! Info;
info(_, _) ->
    not_pid.

%% @doc CAST信息请求
cast(Pid, Info) when is_pid(Pid)->
    gen_server:cast(Pid, Info);
cast(_, _) ->
    not_pid.

%% @doc CALL同步调用
call(Pid, Info) when is_pid(Pid) ->
    ?CALL(Pid, Info);
call(_, _) ->
    not_pid.

start_link(G = #guild_marketplace{id = {Gid, GSrvId}}) ->
    LocalName = list_to_atom(lists:concat(["guild_marketplace_", Gid, "_", bitstring_to_list(GSrvId)])),
    gen_server:start_link({local, LocalName}, ?MODULE, [G], []).

init([GuildMarket = #guild_marketplace{id = Gid, item_list = ItemList}]) ->
    ?INFO("[~w] 公会宝库进程正在启动:...", [?MODULE]),
    process_flag(trap_exit, true),
    ets:insert(guild_marketplace_pids, {Gid, self()}),

    %%开启服务器的时候先做一次5点过期处理
    Now = date:unixtime(),
    {NewItemList, EndItemList, ItemChangeList, ItemDeleteList} = five_update(Now, ItemList, [], [], [], []),
    GuildMarket1 = GuildMarket#guild_marketplace{item_list = NewItemList},
    GuildMarket2 = do_board(EndItemList, ?T(""), ?guild_marketplace_board_type_system_market, ?guild_marketplace_board_operation_end, GuildMarket1),
    update_data(GuildMarket2, all),
    notice_online_guild_members(Gid, ItemChangeList, ?push_26905),
    notice_online_guild_members(Gid, ItemDeleteList, ?push_26906),
    Ref = erlang:send_after(date:next_diff(5, 0, 0) * 1000, self(), five_update),
    put(five_update, Ref),
    %%初始化公会秘境 因为可能一开始Boss结算放入物品到宝库 要先启动了宝库进程才能初始化秘境进程
    guild_secret_area_mgr:info({init, Gid}),
    ?INFO("[~w] 公会宝库进程启动成功:...", [?MODULE]),
    {ok, GuildMarket2}.

%% 放入商品
handle_call({put_into_market, Item, Num, Name}, _From, GuildMarket = #guild_marketplace{id = Gid}) ->
    {Reply, NewGuildMarket} =
        case check_item(Item, Num, GuildMarket) of
            ok ->
                GuildMarket1 = put_into_market([{Item, Num}], Name, ?guild_marketplace_board_type_role, GuildMarket, Gid),
                {ok, GuildMarket1};
            {false, Reason} ->
                {{false, Reason}, GuildMarket}
        end,
    {reply, Reply, NewGuildMarket};
%% 购买商品检测条件执行操作
handle_call({buy_market_check, Id, Num}, _From, GuildMarket) ->
    Reply =
        case check_buy_cond(Id, Num, GuildMarket) of
            {ok, #market_item{base_id = BaseId}, ?true} ->
                {ok, BaseId};
            {ok, MarketItem = #market_item{}, _} ->
                {ok, MarketItem};
            {false, Reason} ->
                {false, Reason}
        end,
    {reply, Reply, GuildMarket};
%% 购买商品执行操作
handle_call({buy_market, Id, Num, Name}, _From, GuildMarket) ->
    {Reply, NewGuildMarket} =
        case check_buy_cond(Id, Num, GuildMarket) of
            {ok, MarketItem = #market_item{base_id = BaseId}, ?true} ->
                GuildMarket1 = buy_market(MarketItem, Num, GuildMarket),
                GuildMarket2 = do_board([{BaseId, Num}], Name, ?guild_marketplace_board_type_role, ?guild_marketplace_board_operation_buy, GuildMarket1),
                update_data(GuildMarket2, all),
                {ok, GuildMarket2};
            {ok, MarketItem = #market_item{base_id = BaseId}, _} ->
                GuildMarket1 = buy_market(MarketItem, Num, GuildMarket),
                GuildMarket2 = do_board([{BaseId, Num}], Name, ?guild_marketplace_board_type_role, ?guild_marketplace_board_operation_buy, GuildMarket1),
                update_data(GuildMarket2, all),
                {ok, GuildMarket2};
            {false, Reason} ->
                {{false, Reason}, GuildMarket}
        end,
    {reply, Reply, NewGuildMarket};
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

%%5点刷新去掉过期的物品
handle_info(five_update, GuildMarket = #guild_marketplace{id = Gid, item_list = ItemList}) ->
    case get(five_update) of
        OldRef when is_reference(OldRef) -> erlang:cancel_timer(OldRef);
        _ -> skip
    end,
    NewRef = erlang:send_after(date:next_diff(5, 0, 0) * 1000, self(), five_update),
    put(five_update, NewRef),
    Now = date:unixtime(),
    {NewItemList, EndItemList, ItemChangeList, ItemDeleteList} = five_update(Now, ItemList, [], [], [], []),
    GuildMarket1 = GuildMarket#guild_marketplace{item_list = NewItemList},
    GuildMarket2 = do_board(EndItemList, ?T(""), ?guild_marketplace_board_type_system_market, ?guild_marketplace_board_operation_end, GuildMarket1),
    update_data(GuildMarket2, all),
    notice_online_guild_members(Gid, ItemChangeList, ?push_26905),
    notice_online_guild_members(Gid, ItemDeleteList, ?push_26906),
    {noreply, GuildMarket2};
%% 系统放入商品
handle_info({put_into_market, Type, Name, ItemList}, GuildMarket = #guild_marketplace{id = Gid}) ->
    NewGuildMarket = put_into_market(ItemList, Name, Type, GuildMarket, Gid),
    InfoList = [{BaseId, Num} || {#item{base_id = BaseId}, Num} <- ItemList],
    ?INFO("公会id:~w, 放入物品:~w", [Gid, InfoList]),
    {noreply, NewGuildMarket};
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
%%检测宝库是否已满
check_item(#item{base_id = BaseId}, Num, #guild_marketplace{item_list = ItemList}) ->
    NumList = [ItemNum || #market_item{base_id = ItemBaseId, num = ItemNum} <- ItemList, ItemBaseId =:= BaseId],
    AllNum = lists:sum(NumList),
        case guild_marketplace_data:get_max_num(BaseId) of
            {?true, MaxPile, Capacity} ->
                MaxItemNum = MaxPile * Capacity,
                case AllNum + Num > MaxItemNum of
                    true ->
                        {false, ?T("东西太多了，宝库已经放不下了~")};
                    _ ->
                        ok
                end;
            {?false, _MaxPile, Capacity} ->
                MaxItemNum = Capacity,
                case AllNum + Num > MaxItemNum of
                    true ->
                        {false, ?T("东西太多了，宝库已经放不下了~")};
                    _ ->
                        case Num =:= 1 of
                            true ->
                                ok;
                            _ ->
                                {false, ?T("参数错误")}
                        end
                end;
            _ ->
                {false, ?T("东西太多了，宝库已经放不下了~")}
        end.


%%将东西放进宝库 ItemList的格式为{#item{}, num}
put_into_market(ItemList, Name, Type, GuildMarket, Gid) ->
    {PutGuildMarket, NoticeItem} = do_put_into_market(ItemList, GuildMarket, []),
    BoardItemList = [{BaseId, Num} || {#item{base_id = BaseId}, Num} <- ItemList],
    BoardGuildMarket = do_board(BoardItemList, Name, Type, ?guild_marketplace_board_operation_put, PutGuildMarket),
    update_data(BoardGuildMarket, all),
    notice_online_guild_members(Gid, NoticeItem, ?push_26904),
    BoardGuildMarket.

%%将东西放进宝库
do_put_into_market([], GuildMarket, NoticeItem) ->
    {GuildMarket, NoticeItem};
do_put_into_market([{#item{base_id = BaseId, attr = Attr, extra = Extra, holy_eqm_attr = HolyEqmAttr, score = Score}, Num} | Rest], GuildMarket = #guild_marketplace{next_booth_id = NextBoothId, item_list = ItemList}, OldNoticeItem) ->
    case guild_marketplace_data:get_max_num(BaseId) of
        {?true, MaxPile, _Capacity} ->
            EndTime = get_end_time(BaseId),
            {NewGuildMarket, NewNoticeItem} =
                case put_into_pile(ItemList, BaseId, Num, MaxPile, EndTime, [], OldNoticeItem) of
                    {ItemList1, Num, NoticeItem1} when Num > 0 ->
                        GuildMarket1 = GuildMarket#guild_marketplace{item_list = ItemList1},
                        {GuildMarket2, NoticeItem2} = put_into_pile1(GuildMarket1, BaseId, Num, MaxPile, EndTime, NoticeItem1),
                        {GuildMarket2, NoticeItem2};
                    {ItemList1, _, NoticeItem1} ->
                        GuildMarket1 = GuildMarket#guild_marketplace{item_list = ItemList1},
                        {GuildMarket1, NoticeItem1}
                end,
            do_put_into_market(Rest, NewGuildMarket, NewNoticeItem);
        {?false, _MaxPile, _Capacity} ->
            EndTime = get_end_time(BaseId),
            SingleItem = #market_item{id = NextBoothId, base_id = BaseId, num = Num, attr = Attr, extra = Extra, holy_eqm_attr = HolyEqmAttr, score = Score, end_time = [{Num, EndTime}]},
            NewGuildMarket = GuildMarket#guild_marketplace{next_booth_id = NextBoothId + 1, item_list = [SingleItem | ItemList]},
            do_put_into_market(Rest, NewGuildMarket, [SingleItem | OldNoticeItem]);
        _ ->
            do_put_into_market(Rest, GuildMarket, OldNoticeItem)
    end.

%%放入物品
put_into_pile1(GuildMarket, _, 0, _, _, NoticeItem) ->
    {GuildMarket, NoticeItem};
put_into_pile1(GuildMarket = #guild_marketplace{next_booth_id = NextBoothId, item_list = ItemList}, BaseId, Num, MaxPile, EndTime, OldNoticeItem) when Num > MaxPile ->
    SingleItem = #market_item{id = NextBoothId, base_id = BaseId, num = MaxPile, end_time = [{MaxPile, EndTime}]},
    NewGuildMarket = GuildMarket#guild_marketplace{next_booth_id = NextBoothId + 1, item_list = [SingleItem | ItemList]},
    LastNum = max(0, Num - MaxPile),
    put_into_pile1(NewGuildMarket, BaseId, LastNum, MaxPile, EndTime, [SingleItem | OldNoticeItem]);
put_into_pile1(GuildMarket = #guild_marketplace{next_booth_id = NextBoothId, item_list = ItemList}, BaseId, Num, MaxPile, EndTime, OldNoticeItem) ->
    SingleItem = #market_item{id = NextBoothId, base_id = BaseId, num = Num, end_time = [{Num, EndTime}]},
    NewGuildMarket = GuildMarket#guild_marketplace{next_booth_id = NextBoothId + 1, item_list = [SingleItem | ItemList]},
    put_into_pile1(NewGuildMarket, BaseId, 0, MaxPile, EndTime, [SingleItem | OldNoticeItem]).


%%放入没有堆叠满的物品
put_into_pile([], _, Num, _, _, OldItemList, NoticeItem) ->
    {OldItemList, Num, NoticeItem};
put_into_pile(LastItemList, _, 0, _, _, OldItemList, NoticeItem) ->
    {LastItemList ++ OldItemList, 0, NoticeItem};
put_into_pile([MarketItem = #market_item{base_id = BaseId, num = OldNum, end_time = EndTimeList} | Rest], BaseId, Num, MaxPile, EndTime, OldItemList, OldNoticeItem) ->
    PutNum =
        case OldNum + Num =< MaxPile of
            true ->
                Num;
            _ ->
                max(0, MaxPile - OldNum)
        end,
    NewEndTimeList =
    case lists:keyfind(EndTime, 2, EndTimeList) of
        {OldEndNum, EndTime} ->
            NewEndNum = OldEndNum + PutNum,
            lists:keystore(EndTime, 2, EndTimeList, {NewEndNum, EndTime});
        _ ->
            lists:keystore(EndTime, 2, EndTimeList, {PutNum, EndTime})
    end,
    NewMarketItem = MarketItem#market_item{num = OldNum + PutNum, end_time = NewEndTimeList},
    LastNum = max(0, Num - PutNum),
    put_into_pile(Rest, BaseId, LastNum, MaxPile, EndTime, [NewMarketItem | OldItemList], [NewMarketItem | OldNoticeItem]);
put_into_pile([MarketItem | Rest], BaseId, Num, MaxPile, EndTime, OldItemList, OldNoticeItem) ->
    put_into_pile(Rest, BaseId, Num, MaxPile, EndTime, [MarketItem | OldItemList], OldNoticeItem).


%%获得过期的时间戳 统一为过期当天的5点
get_end_time(BaseId) ->
    case guild_marketplace_data:get_end_day(BaseId) of
        EndDay when is_integer(EndDay) ->
            Now = date:unixtime(),
            EndTime = 86400 * EndDay,
            EndUnixtime = Now + EndTime,
            RealEndUnixtime = date:unixtime({five, EndUnixtime}),
            RealEndUnixtime;
        _ ->
            Now = date:unixtime(),
            EndTime = 86400,
            EndUnixtime = Now + EndTime,
            RealEndUnixtime = date:unixtime({five, EndUnixtime}),
            RealEndUnixtime
    end.

%%5点清除过期物品
five_update(_, [], OldItemList, EndItemList, OldItemChangeList, OldItemDeleteList) ->
    {OldItemList, EndItemList, OldItemChangeList, OldItemDeleteList};
five_update(Now, [MarketItem = #market_item{id = Id, base_id = BaseId, end_time = EndTimeList, num = ItemNum} | Rest], OldItemList, EndItemList, OldItemChangeList, OldItemDeleteList) ->
    {EndNum, NewEndTimeList} = end_time(EndTimeList, Now, 0, []),
    case ItemNum > EndNum of
        true ->
            case EndNum > 0 of
                true ->
                    %%整个格子部分数量过期 减数量
                    NewMarketItem = MarketItem#market_item{num = ItemNum - EndNum, end_time = NewEndTimeList},
                    five_update(Now, Rest, [NewMarketItem | OldItemList], [{BaseId, EndNum} | EndItemList], [{Id, ItemNum - EndNum, NewEndTimeList} | OldItemChangeList], OldItemDeleteList);
                _ ->
                    %%整个格子没有数量过期
                    five_update(Now, Rest, [MarketItem | OldItemList], EndItemList, OldItemChangeList, OldItemDeleteList)
            end;

        _ ->
        %%整个格子物品全部过期 删掉
            five_update(Now, Rest, OldItemList, [{BaseId, EndNum} | EndItemList], OldItemChangeList, [Id | OldItemDeleteList])
    end.

%%统计出过期的数量和去掉过期的数据
end_time([], _, SumNum, OldEndTimeList) ->
    {SumNum, OldEndTimeList};
end_time([{Num, EndTime}| Rest], Now, SumNum, OldEndTimeList) when EndTime =< Now ->
    end_time(Rest, Now, Num + SumNum, OldEndTimeList);
end_time([EndTime | Rest], Now, SumNum, OldEndTimeList) ->
    end_time(Rest, Now, SumNum, [EndTime | OldEndTimeList]).

%%检测购买商品的条件
check_buy_cond(Id, Num, #guild_marketplace{item_list = ItemList}) ->
    check_buy([id, num, pile], ItemList, #{id => Id, num => Num}).
check_buy([], _, #{market_item := MarketItem, flag := Flag}) ->
    {ok, MarketItem, Flag};
check_buy([id | Rest], ItemList, Args = #{id := Id}) ->
    case lists:keyfind(Id, #market_item.id, ItemList) of
        MarketItem = #market_item{} ->
            check_buy(Rest, ItemList, Args#{market_item => MarketItem});
        _ ->
            {false, ?T("来晚了一步，物品已经不在了~")}
    end;
check_buy([num | Rest], ItemList, Args = #{market_item := #market_item{num = ItemNum}, num := Num}) ->
    case Num =< ItemNum of
        true ->
            check_buy(Rest, ItemList, Args);
        _ ->
            {false, ?T("没有这么多商品")}
    end;
check_buy([pile | Rest], ItemList, Args = #{market_item := #market_item{base_id = BaseId}}) ->
    case guild_marketplace_data:get_max_num(BaseId) of
        {Flag, _, _} ->
            check_buy(Rest, ItemList, Args#{flag => Flag});
        _ ->
            {false, ?T("没有该商品")}
    end;
check_buy(_, _, _) ->
    {false, ?T("参数错误")}.

%% 去掉宝库里的商品
buy_market(MarketItem = #market_item{id = Id, num = ItemNum, end_time = EndTimeList}, Num, GuildMarket = #guild_marketplace{id = Gid, item_list = ItemList}) when Num < ItemNum ->
    NewEndTimeList = buy_end_time(EndTimeList, Num),
    NewMarketItem = MarketItem#market_item{num = ItemNum - Num, end_time = NewEndTimeList},
    NewItemList = lists:keystore(Id, #market_item.id, ItemList, NewMarketItem),
    NewGuildMarket = GuildMarket#guild_marketplace{item_list = NewItemList},
    notice_online_guild_members(Gid, [{Id, ItemNum - Num, NewEndTimeList}], ?push_26905),
    NewGuildMarket;
buy_market(#market_item{id = Id}, _Num, GuildMarket = #guild_marketplace{id = Gid, item_list = ItemList}) ->
    NewItemList = lists:keydelete(Id, #market_item.id, ItemList),
    NewGuildMarket = GuildMarket#guild_marketplace{item_list = NewItemList},
    notice_online_guild_members(Gid, [Id], ?push_26906),
    NewGuildMarket.

%%去掉过期时间
buy_end_time(EndTimeList, Num) ->
    SortEndTimeList = lists:keysort(2, EndTimeList),
    NewEndTimeList = buy_end_time1(SortEndTimeList, Num, []),
    NewEndTimeList.
buy_end_time1(Rest, 0, OldEndTimeList) ->
    Rest ++ OldEndTimeList;
buy_end_time1([], _, OldEndTimeList) ->
    OldEndTimeList;
buy_end_time1([{EndNum, EndTime} | Rest], Num, OldEndTimeList) ->
    case Num < EndNum of
        true ->
            NewEndNum = EndNum - Num,
            buy_end_time1(Rest, 0, [{NewEndNum, EndTime} | OldEndTimeList]);
        _ ->
            NewNum = Num - EndNum,
            buy_end_time1(Rest, NewNum, OldEndTimeList)
    end.

%%公告上榜操作 (过期物品特殊处理 5个物品算一条公告)
do_board(ItemList, Name, Type, Operation = ?guild_marketplace_board_operation_end, GuildMarket = #guild_marketplace{board_list = BoardList}) ->
    case board_item_list(ItemList, []) of
        [] ->
            GuildMarket;
        BoardItemList ->
            Now = date:unixtime(),
            NewBoardList = do_board_operation_end(BoardItemList, BoardList, Type, Name, Operation, Now),
            NewGuildMarket = GuildMarket#guild_marketplace{board_list = NewBoardList},
            NewGuildMarket
    end;
do_board(ItemList, Name, Type, Operation, GuildMarket = #guild_marketplace{board_list = BoardList}) ->
    case board_item_list(ItemList, []) of
        [] ->
            GuildMarket;
        BoardItemList ->
            EndBoardList = end_time_board(BoardList),
            Now = date:unixtime(),
            MarketBoard = #market_board{type = Type, name = Name, operation = Operation, reward_list = BoardItemList, unixtime = Now},
            NewBoardList = [MarketBoard | EndBoardList],
            NewGuildMarket = GuildMarket#guild_marketplace{board_list = NewBoardList},
            NewGuildMarket
    end.

%%公告如果满了就去掉最旧的数据
end_time_board(BoardList) ->
    MaxNum = ?guild_marketplace_board_num,
    case length(BoardList) < MaxNum of
        true ->
            BoardList;
        _ ->
            case lists:keysort(#market_board.unixtime, BoardList) of
                [#market_board{} | Rest] ->
                    Rest;
                _ ->
                    BoardList
            end
    end.

%%筛选不需要上公告的商品
board_item_list([], OldList) ->
    OldList;
board_item_list([{BaseId, Num} | Rest], OldList) ->
    case guild_marketplace_data:get_is_board(BaseId) of
        ?true ->
            board_item_list(Rest, [{BaseId, Num} | OldList]);
        _ ->
            board_item_list(Rest, OldList)
    end;
board_item_list(_, OldList) ->
    OldList.

%%推送物品变换协议
notice_online_guild_members(Gid, NoticeList, Code) ->
    case guild_lib:info(by_id, Gid) of
        {ok, #guild{members = Member}} ->
            [role:apply(async, Pid, {?MODULE, push, [Code, NoticeList]}) || #guild_member{pid = Pid} <- Member, is_pid(Pid)];
        _ ->
            false
    end.

%%筛选过期时间 只要最小的
screen_end_time([], OldNoticeList) ->
    OldNoticeList;
screen_end_time([{Id, ItemNum, EndTimeList} | Rest], OldNoticeList) ->
    NewEndTimeList =
        case lists:keysort(2, EndTimeList) of
            [{Num, EndTime} | _] ->
                [{Num, EndTime}];
            _ ->
                []
        end,
    screen_end_time(Rest, [{Id, ItemNum, NewEndTimeList} | OldNoticeList]);
screen_end_time(_, OldNoticeList) ->
    OldNoticeList.

%%过期物品组合5个物品为一条公告
do_board_operation_end([], NewBoardList, _, _, _, _) ->
    NewBoardList;
do_board_operation_end(BoardItemList, BoardList, Type, Name, Operation, Now) ->
    {NewBoardItemList, LastBoardItemList} = get_five_num(5, BoardItemList, []),
    EndBoardList = end_time_board(BoardList),
    MarketBoard = #market_board{type = Type, name = Name, operation = Operation, reward_list = NewBoardItemList, unixtime = Now},
    NewBoardList = [MarketBoard | EndBoardList],
    do_board_operation_end(LastBoardItemList, NewBoardList, Type, Name, Operation, Now);
do_board_operation_end(_, NewBoardList, _, _, _, _) ->
    NewBoardList.

%%将5个物品合成一条
get_five_num(Num, BoardItemList, NewBoardItemList) when Num =< 0 ->
    {NewBoardItemList, BoardItemList};
get_five_num(_Num, [], NewBoardItemList) ->
    {NewBoardItemList, []};
get_five_num(Num, [One | Rest], NewBoardItemList) ->
    get_five_num(Num - 1, Rest, [One | NewBoardItemList]);
get_five_num(_, BoardItemList, NewBoardItemList)->
    {NewBoardItemList, BoardItemList}.