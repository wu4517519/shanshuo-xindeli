%%----------------------------------------------------
%  礼包
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(gift).
-export([
    open/4
    ,chose/6
    ,exchange_expire/4
    ,get_show_items/3
    ,open_exchange_expire_gift/5
]).

-include("common.hrl").
-include("role.hrl").
-include("gift.hrl").
-include("item.hrl").
-include("var.hrl").
-include("gain.hrl").
-include("partner.hrl").
-include("log.hrl").

%% @doc 开启礼包
-spec open(#role{}, pos_integer(), pos_integer(), pos_integer()) -> {ok, #role{}} | {false, bitstring()}.
open(Role, GiftBid, Bind, Num) when Num > 0 ->
    case gift_data:get(GiftBid) of
        GiftData = #gift_data{loss = Loss} ->
            case check([max_open, day_open, bag_pos], Role, GiftData, Num) of
                true ->
                    GL = format:val_to_loss(Loss, open_gift),
                    case role_gain:do(Role, GL) of
                        {false, #loss{msg = Msg}} ->
                            {false, Msg};
                        {ok, Role1} ->
                            {Role2, GetAllItems} = do_open(Role1, GiftData, Bind, Num),
                            GetItems = item_lib:merge(GetAllItems, []),
                            GL1 = format:val_to_gain(GetItems, open_gift),
                            case role_gain:do_notice(Role2, GL1) of
                                {false, #gain{msg = Msg}} ->
                                    {false, Msg};
                                {ok, NRole} ->
                                    notice(GetAllItems, GiftData, Num, NRole),
                                    notice_spec(GetItems, <<", ">>, GiftBid, Num, NRole),
                                    log:log_gain(GL, Role, NRole, ?log_open_gift, util:fbin("开启礼包:~w*~w", [GiftBid, Num])),
                                    log:log_gain(GL1, Role, NRole, ?log_open_gift, util:fbin("开启礼包:~w*~w", [GiftBid, Num])),
                                    {ok, NRole}
                            end
                    end;
                {false, Reason} ->
                    {false, Reason}
            end;
        _ ->
            {false, ?T("礼包数据不存在")}
    end;
open(_Role, _GiftBid, _Bind, _Num) ->
    {false, ?T("礼包开启数量错误")}.
do_open(Role, GiftData = #gift_data{items = BaseItems0}, Bind, Num) ->
    BaseItems = get_base_items(BaseItems0, Role, Bind, Num, []),
    {Role1, RandItems} = get_rand_items(Role, GiftData, Bind, Num),
    {Role1, RandItems ++ BaseItems}.

%% @doc 取出礼包内道具 处理抽奖出获得打开礼包
get_show_items(Role, ItemId, ItemNum) ->
    case item_data:get(ItemId) of
        #item_base{type = ?item_type_gift, gain_type = ?item_gain_type_to_use} ->
            case gift_data:get(ItemId) of
                GiftData = #gift_data{} ->
                    {NRole, Items1} = do_open(Role, GiftData, 1, ItemNum),
                    {NRole, [{I, N}||{I, _, N}<-Items1]};
                _ ->
                    {Role, [{ItemId, ItemNum}]}
            end;
        _ -> {Role, [{ItemId, ItemNum}]}
    end.



%% @doc 打开商城特惠时效礼包
open_exchange_expire_gift(Role, GiftBid, Bind, Num, EId) when Num > 0 ->
    case gift_data:get(GiftBid) of
        GiftData = #gift_data{loss = Loss, name = GiftName} ->
            case check([max_open, day_open, bag_pos], Role, GiftData, Num) of
                true ->
                    GL = format:val_to_loss(Loss, open_gift),
                    case role_gain:do(Role, GL) of
                        {ok, Role1} ->
                            {NewRole, GetItems} = do_open(Role1, GiftData, Bind, Num),
                            GL1 = format:val_to_gain(GetItems, open_gift),
                            {Items, Assets} = format:gain_to_items_assets(GL1),
                            Title = util:fbin(?T("~ts每日奖励"), [GiftName]),
                            Subject = util:fbin(?T("亲爱的玩家，您购买的~ts每日奖励已送达，请确认查收（剩余每日奖励天数：~w）"),
                                                [GiftName, exchange_gift:expire_rest_num(NewRole, EId)]),
                            mail:send(NewRole, {Title, Subject, Assets, Items, "商城特惠时效礼包"}),
                            {ok, NewRole};
                        {false, #loss{msg = Msg}} ->
                            {false, Msg}
                    end;
                {false, Reason} ->
                    {false, Reason}
            end;
        _ ->
            {false, ?T("礼包数据不存在")}
    end;
open_exchange_expire_gift(_Role, _GiftBid, _Bind, _Num, _EId) ->
    {false, ?T("礼包开启数量错误")}.

%% @doc 自选礼包
-spec chose(#role{}, pos_integer(), 0|1, pos_integer(), list(), pos_integer()) -> {ok, #role{}} | {false, bitstring()}.
chose(Role = #role{sex = Sex, career = Career, lev = Lev}, GiftId, Bind, Num, ChoseIds, SortId) ->
    L = [I || I = #gift_chose_data{bid = Bid, sex = NeedSex, career = NeedCareer, min_lev = MinLev, max_lev = MaxLev, sort_id = SId}
              <- gift_data:chose_list(GiftId)
              ,(NeedSex =:= ?sex_unknown orelse NeedSex =:= Sex)
              ,(NeedCareer =:= ?career_normal orelse NeedCareer =:= Career)
              ,(MaxLev =:= 0 orelse Lev =< MaxLev)
              ,Lev >= MinLev
              ,lists:member(Bid, ChoseIds)
              ,SId =:= SortId
        ],
    case do_chose(L, Role, Bind, Num, []) of
        {false, Reason} ->
            {false, Reason};
        {ok, Role1, GetItems0} ->
            GetItems = item_lib:merge(GetItems0, []),
            GL = format:val_to_gain(GetItems, open_gift),
            case role_gain:do_notice(Role1, GL) of
                {false, #gain{msg = Msg}} ->
                    {false, Msg};
                {ok, NRole} ->
                    notice_spec(GetItems, <<",">>, GiftId, Num, NRole),
                    log:log_gain(GL, Role, NRole, ?log_open_gift, util:fbin("开启自选礼包:~w*~w", [GiftId, Num])),
                    {ok, NRole}
            end
    end.
do_chose([], _Role, _Bind, _Num, []) ->
    {false, ?T("开启礼包失败")};
do_chose([], Role, _Bind, _Num, Items) ->
    {ok, Role, Items};
do_chose([#gift_chose_data{bid=Bid, bind=Bind0, num=N, auto_open = AutoOpen} | T], Role, Bind, Num, Items) ->
    case gift_data:get(Bid) of
        GiftData = #gift_data{} when AutoOpen =:= ?true ->
            case check([max_open, day_open, bag_pos], Role, GiftData, N*Num) of
                true ->
                    {NRole, GetItems} = do_open(Role, GiftData, max(Bind0,Bind), N*Num),
                    do_chose(T, NRole, Bind, Num, GetItems ++ Items);
                {false, Reason} ->
                    {false, Reason}
            end;
        _ ->
            do_chose(T, Role, Bind, Num, [{Bid,max(Bind,Bind0),Num*N} | Items])
    end.

%% @doc 商城时效礼包
exchange_expire(Role, Item = #item{base_id = GiftBid, bind = Bind}, #item_base{effect = Effect}, Num) ->
    case lists:keyfind(?item_effect_exchange_expire, 1, Effect) of
        {?item_effect_exchange_expire, {EId, ExpireTime}} ->
            case exchange_gift:check_expire(Role, EId) of
                ok ->
                    {ok, ExpireRole} = exchange_gift:activate_expire(Role, EId, ExpireTime, Item, Num),
                    case open_exchange_expire_gift(ExpireRole, GiftBid, Bind, Num, EId) of
                        {ok, NewRole} ->
                            {ok, NewRole};
                        {false, Msg} ->
                            {false, Msg}
                    end;
                {false, Msg} ->
                    {false, Msg}
            end;
        _ ->
            {false, ?T("无法使用礼包效果")}
    end.

%% @doc 判断礼包是否可以开启
check([], _Role, _GiftData, _Num) ->
    true;
check([Label | T], Role, GiftData, Num) ->
    case check(Label, Role, GiftData, Num) of
        true -> check(T, Role, GiftData, Num);
        {false, Reason} -> {false, Reason}
    end;
check(max_open, Role, #gift_data{id = GiftBid, max_open = MaxOpen}, Num) when MaxOpen > 0 ->
    N = var:get_list_val(Role, acc, ?var_gift, GiftBid),
    case N + Num > MaxOpen of
        true -> {false, ?T("礼包累计开启数量超出上限")};
        _ -> true
    end;
check(max_open, _Role, _GiftData, _Num) ->
    true;
check(day_open, Role, #gift_data{id = GiftBid, day_open = MaxOpen}, Num) when MaxOpen > 0 ->
    N = var:get_list_val(Role, day, ?var_gift, GiftBid),
    case N + Num > MaxOpen of
        true -> {false, ?T("礼包今天开启数量超出上限")};
        _ -> true
    end;
check(day_open, _Role, _GiftData, _Num) ->
    true;
check(bag_pos, Role, #gift_data{id = GiftId, items = BaseItems0, rand_num = RandNum}, Num) when RandNum > 0 ->
    BaseItems = get_base_items(BaseItems0, Role, 1, Num, []),
    RandItems = rand_list_data(GiftId, Role),
    NeedPos = item_lib:calc_need_pos(BaseItems) + Num * lists:sum(lists:sublist(lists:reverse(lists:sort([item_lib:calc_need_pos({Bid,N}) || #gift_rand_data{bid = Bid, num = N} <- RandItems])), RandNum)),
    FreePos = package:free(Role#role.p_bag),
    case FreePos >= NeedPos of %% 初步预算需要最大格子数量
        true -> true;
        _ -> {false, util:fbin(?T("需要~w个空格子才能开启礼包"), [NeedPos])}
    end;
check(bag_pos, _Role, _GiftData, _Num) ->
    true;
check(_Label, _Role, _GiftData, _Num) ->
    {false, ?T("礼包开启异常")}.

%% 获取固定产出物品
get_base_items([], _Role, _Bind, _Num, Items) ->
    Items;
get_base_items([{Bid,N} | T], Role, Bind, Num, Items) ->
    get_base_items(T, Role, Bind, Num, [{Bid,1,N*Num} | Items]);
get_base_items([{Bid,Bind0,N} | T], Role, Bind, Num, Items) ->
    get_base_items(T, Role, Bind, Num, [{Bid,max(Bind,Bind0),N*Num} | Items]);
get_base_items([{sex,Bid,Bind0,N,NeedSex} | T], Role = #role{sex = Sex}, Bind, Num, Items)
  when NeedSex =:= ?sex_unknown orelse NeedSex =:= Sex ->
    get_base_items(T, Role, Bind, Num, [{Bid,max(Bind,Bind0),N*Num} | Items]);
get_base_items([{career,Bid,Bind0,N,NeedCareer} | T], Role = #role{career = Career}, Bind, Num, Items)
  when NeedCareer =:= ?career_normal orelse NeedCareer =:= Career ->
    get_base_items(T, Role, Bind, Num, [{Bid,max(Bind,Bind0),N*Num} | Items]);
get_base_items([_ | T], Role, Bind, Num, Items) ->
    get_base_items(T, Role, Bind, Num, Items).

%% @doc 随机产出礼包
get_rand_items(Role, GiftData = #gift_data{rand_num = RandNum}, Bind, Num) when RandNum > 0 andalso Num > 0 ->
    do_rand_items(Num, Role, GiftData, Bind, []);
get_rand_items(Role, _GiftData, _Bind, _Num) ->
    {Role, []}.

%% 先随机优先的物品, 这个地方写死了去随机优先物品时候是放回随机
rand_priority_items(Role, [], TotalNum, _Bind, ResultItems) -> {Role, ResultItems, TotalNum};
rand_priority_items(Role, _, TotalNum, _Bind, ResultItems) when TotalNum =< 0 -> {Role, ResultItems, 0};
rand_priority_items(Role, [{GiftId, RandNums} | T], TotalNum, Bind, ResultItems) ->
    {RandNum0, _} = list_util:keyrand(RandNums, 2),
    RandNum = min(RandNum0, TotalNum),
    {Role1, ResultItems1} = do_rand_items_(Role, GiftId, ?GIFT_RAND_TYPE_BACK, RandNum),
    rand_priority_items(Role1, T, TotalNum - RandNum, Bind, ResultItems ++ ResultItems1).

do_rand_items(0, Role, _GiftData, Bind, Items) ->
    {Role, [{Bid,max(Bind,Bind0),Num} || #gift_rand_data{bid=Bid,bind=Bind0,num=Num} <- Items]};
do_rand_items(N, Role, GiftData = #gift_data{id = GiftId, rand_type = RandType, rand_num = RandNum, priority_rand_gifts = PriorityItems, stat_num = StatNum}, Bind, Items) ->
    {Role1, Items1, RemainCount} = rand_priority_items(Role, PriorityItems, RandNum, Bind, []),
    case RemainCount of
        0 ->
            Role2 = util:if_true(StatNum =:= 1, var:acc_list_val(Role1, acc, ?var_gift_num, GiftId), Role1),
            do_rand_items(N - 1, Role2, GiftData, Bind, Items ++ Items1);
        _ ->
            {Role2, Items2} = do_rand_items_(Role1, GiftId, RandType, RemainCount),
            Role3 = util:if_true(StatNum =:= 1, var:acc_list_val(Role2, acc, ?var_gift_num, GiftId), Role2),
            do_rand_items(N - 1, Role3, GiftData, Bind, Items ++ Items1 ++ Items2)
    end.


do_rand_items_(Role, GiftId, RandType, RandNum) ->
    RandItems = rand_list_data(GiftId, Role),
    CanOutItems = can_out_items(RandItems, Role),
    MustOutItems = must_out_items(CanOutItems, Role),
    OutItems = case length(MustOutItems) of
                   RandNum -> MustOutItems;
                   Len when RandNum > Len -> MustOutItems ++ do_rand_items1(RandType, CanOutItems -- MustOutItems, #gift_rand_data.rand, RandNum - Len);
                   _ -> list_util:keyrand_more(MustOutItems, #gift_rand_data.rand, RandNum)
               end,
    NRole = update_out_times(RandItems, OutItems, Role),
    {NRole, OutItems}.

do_rand_items1(?GIFT_RAND_TYPE_NOT_BACK, RandItems, Key, Num) ->
    list_util:keyrand_more(RandItems, Key, Num);
do_rand_items1(?GIFT_RAND_TYPE_BACK, RandItems, Key, Num) ->
    list_util:keyrand_more2(RandItems, Key, Num).

%% 获取可出列表
can_out_items(L, Role) ->
    Fun = fun(I = #gift_rand_data{id = GiftId, bid = Bid, num = Num, can_out = N, can_out2 = N2, max_out = MaxOut}, Acc) ->
                AllCount = var:get_list_val(Role, acc, ?var_gift_must, {GiftId, Bid, Num}),
                Count = var:get_list_val(Role, acc, ?var_gift_max_out, {GiftId, Bid, Num}),
                Flag1 = (MaxOut =:= 0 orelse Count < MaxOut),
                Flag2 = (N =:= 0 orelse AllCount>=N),
                if
                    Count == 0, Flag1, Flag2 ->
                        [I|Acc];
                    Count =/= 0, Flag1, AllCount>=N2 ->
                        [I|Acc];
                    true ->
                        Acc
                end
        end,
    lists:foldl(Fun, [], L).
%%     [I || I = #gift_rand_data{id = GiftId, bid = Bid, num = Num, can_out = N, can_out2 = N2, max_out = MaxOut} <- L, 
%%           (N =:= 0 orelse var:get_list_val(Role, acc, ?var_gift_max_out, {GiftId, Bid, Num})>=N),
%%           var:get_list_val(Role, acc, ?var_gift_must, {GiftId, Bid, Num}, N2) >= N2,
%%           (MaxOut =:= 0 orelse var:get_list_val(Role, acc, ?var_gift_max_out, {GiftId, Bid, Num}) < MaxOut)].
%% 获取必出列表
must_out_items(L, Role) ->
    [I || I = #gift_rand_data{id = GiftId, bid = Bid, num = Num, must_out = N} <- L, N > 0, var:get_list_val(Role, acc, ?var_gift_must, {GiftId, Bid, Num}) >= N].

%% 更新开启次数
update_out_times([], [], Role) ->
    Role;
update_out_times([], [#gift_rand_data{id = GiftId, bid = Bid, num = Num, can_out2 = N, max_out = MaxOut} | T], Role) when MaxOut > 0 orelse N>0 ->
    NRole = var:acc_list_val(Role, acc, ?var_gift_max_out, {GiftId, Bid, Num}),
    update_out_times([], T, NRole);
update_out_times([], [_ | T], Role) ->
    update_out_times([], T, Role);
update_out_times([#gift_rand_data{can_out = 0, can_out2 = 0, must_out = 0} | T], OutItems, Role) ->
    update_out_times(T, OutItems, Role);
update_out_times([I = #gift_rand_data{id = GiftId, bid = Bid, num = Num} | T], OutItems, Role) ->
    NRole = case lists:member(I, OutItems) of
        true -> var:del_list_val(Role, acc, ?var_gift_must, {GiftId, Bid, Num});
        _ -> var:acc_list_val(Role, acc, ?var_gift_must, {GiftId, Bid, Num})
    end,
    update_out_times(T, OutItems, NRole).
rand_list_data(GiftId, Role = #role{sex = Sex, career = Career, lev = Lev}) ->
    L = gift_data:rand_list(GiftId),
    N = var:get_list_val(Role, acc, ?var_gift_num, GiftId),
    Fun = fun(I = #gift_rand_data{rand_list = RandList}) ->
        case [Rand1 || {Min, Max, Rand1} <- RandList, N >= Min, N =< Max] of 
            [Rand1 | _] -> I#gift_rand_data{rand = Rand1};
            _ -> I 
        end
    end,
    [Fun(I) || I = #gift_rand_data{sex = NeedSex, career = NeedCareer, min_lev = MinLev, max_lev = MaxLev} <- L
          ,(NeedSex =:= ?sex_unknown orelse NeedSex =:= Sex)
          ,(NeedCareer =:= ?career_normal orelse NeedCareer =:= Career)
          ,(MaxLev =:= 0 orelse Lev =< MaxLev)
          ,Lev >= MinLev
    ].

%% 查找需公告物品
find_notice_items(AllItems, NoticeItems) ->
    [T||T = {Bid,_,Num} <- AllItems, (lists:member(Bid, NoticeItems) orelse lists:member({Bid,Num}, NoticeItems))].

%% @doc 开礼包公告
notice(AllItems, #gift_data{id = GiftId, notice_items = NoticeItems}, Num, Role) ->
    case find_notice_items(AllItems, NoticeItems) of
        NeedNoticeItems = [_ | _] ->
            Msg = color:msg(?T("恭喜~ts打开~ts,金光一闪,获得了：~ts"), [Role, {item, {GiftId, Num}}, {item, NeedNoticeItems}]),
            %% ?DEBUG("~ts==~w NoticeItems=~w AllItems=~w", [Msg, NeedNoticeItems, NoticeItems, AllItems]),
            notice:broadcast(world, undefined, rumor_left_top, Msg);
        _ -> skip
    end.

%% @doc 礼包特殊传闻
notice_spec(GetItems, Split, Bid, Num, Role) ->
    ItemMsg = make_spec_notice(GetItems, Split, partner, <<>>),
    case ItemMsg of
        <<>> -> ok;
        _ ->
            Msg = color:msg(?T("恭喜~ts打开~ts，金光一闪，获得了~ts"), [Role, {item, {Bid, Num}}, ItemMsg]),
            notice:broadcast(world, undefined, rumor_left_top, Msg)
    end.

make_spec_notice([], _Split, _Label, Acc) -> Acc;
make_spec_notice([{Bid, Num} | Rest], Split, Label, Acc) ->
    Msg = do_make_spec_notice(Bid, Num, Label),
    NewAcc = add_split_bin(Msg, Split, Acc),
    make_spec_notice(Rest, Split, Label, NewAcc);
make_spec_notice([{Bid, _Bind, Num} | Rest], Split, Label, Acc) ->
    Msg = do_make_spec_notice(Bid, Num, Label),
    NewAcc = add_split_bin(Msg, Split, Acc),
    make_spec_notice(Rest, Split, Label, NewAcc);
make_spec_notice([_ | Rest], Split, Label, Acc) ->
    make_spec_notice(Rest, Split, Label, Acc).

do_make_spec_notice(Bid, _Num, partner) ->
    case item_data:get(Bid) of
        #item_base{effect = Effect} ->
            case lists:keyfind(?item_effect_add_partner, 1, Effect) of
                {_, PtnBid} ->
                    case partner_data:get_base(PtnBid) of
                        #partner_base_data{rare_type = RareType, name = PtnName, init_star = Star} ->
                            util:fbin("~ts英雄~ts", [partner_lib:rare_type_name(RareType), color:format({partner, {PtnBid, 0, PtnName, 0, <<>>, Star, ?false}})]);
                        _ -> <<>>
                    end;
                _ -> <<>>
            end;
        _ -> <<>>
    end;
do_make_spec_notice(_Bid, _Num, _Label) -> <<>>.

%% @doc 添加二进制分隔符
add_split_bin(<<>>, _Split, Rtn) -> Rtn;
add_split_bin(Add, Split, Rtn) when is_binary(Add) -> 
    case Rtn of
        <<>> ->
            <<Add/binary>>;
        _ ->
            <<Rtn/binary, Split/binary, Add/binary>>
    end;
add_split_bin(_Add, _Split, Rtn) -> Rtn.
