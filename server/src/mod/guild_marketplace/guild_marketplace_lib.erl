%%----------------------------------------------------
%% 公会宝库
%%
%% @author linguohui
%%----------------------------------------------------
-module(guild_marketplace_lib).
-export([
    push/2
    ,sell_market/4
    ,buy_market/3
    ,screen_item/2
]).
-include("common.hrl").
-include("role.hrl").
-include("guild.hrl").
-include("guild_marketplace.hrl").
-include("item.hrl").
-include("var.hrl").
-include("gain.hrl").
-include("package.hrl").

%% @doc 推送相关协议
-spec push(pos_integer(), #role{}) -> ok.
push(26900, Role = #role{guild_bag = #guild_bag{id = Gid}}) ->
    DayLimit = var:get_var(Role, day, ?var_day_guild_marketplace_buy, []),
    case guild_marketplace:get_guild_marketplace(Gid) of
        #guild_marketplace{item_list = ItemList} ->
            NewItemList = screen_item(ItemList, []),
            role:pack_send(26900, {NewItemList, DayLimit});
        _ ->
            role:pack_send(26900, {[], DayLimit})
    end,
    ok;
push(26903, #role{guild_bag = #guild_bag{id = Gid}}) ->
    case guild_marketplace:get_guild_marketplace(Gid) of
        #guild_marketplace{board_list = BoardList} ->
            role:pack_send(26903, {BoardList});
        _ ->
            role:pack_send(26903, {[]})
    end,
    ok;
push(_, _) ->
    ok.

%% @doc 出售商品
-spec sell_market(pos_integer(), pos_integer(), pos_integer(), #role{}) -> {ok, #role{}} | {false, string()}.
sell_market(Id, Num, Storage, Role = #role{name = Name}) ->
    %%检测出售条件
    case check_sell_cond(Id, Num, Storage, Role) of
        {ok, Item = #item{base_id = BaseId}, Gid, RadioNum} ->
            %%执行资产扣除和获得
            case sell_loss_and_gain(Item, Num, Storage, RadioNum, Role) of
                {ok, Role1, LogGainLoss} ->
                    %%操作商品数据 因为涉及ets操作,需要放在最后一步
                    case put_into_market(Gid, Item, Num, Name) of
                        ok ->
                            Time = var:get_var(Role1, day, ?var_day_guild_marketplace_time, 0),
                            NewRole = var:set_var(Role1, day, ?var_day_guild_marketplace_time, Time + 1),
                            MaxTime = ?guild_marketplace_sell_time,
                            LastTime = max(0, MaxTime - Time - 1),
                            notice:alert(util:fbin(?T("放入成功，剩余放入次数：~w"), [LastTime])),
                            log:log_gain(LogGainLoss, Role, NewRole, ?LS("公会宝库出售"), util:fbin("出售商品id:~w 数量~w", [BaseId, Num])),
                            {ok, NewRole};
                        {false, Reason} ->
                            {false, Reason};
                        _ ->
                            {false, ?T("出售商品失败")}
                    end;
                {false, Reason} ->
                    {false, Reason};
                _ ->
                    {false, ?T("出售商品失败")}
            end;
        {false, Reason} ->
            {false, Reason};
        _ ->
            {false, ?T("出售商品失败")}
    end.

%% @doc 购买商品
-spec buy_market(pos_integer(), pos_integer(), #role{}) -> {ok, #role{}} | {false, string()}.
buy_market(Id, Num, Role = #role{name = Name, guild_bag = #guild_bag{id = Gid, pid = Pid}}) when is_pid(Pid) ->
    case check_market(Id, Num, Gid) of
        {ok, BaseId} when is_integer(BaseId) ->
            case buy_loss(BaseId, Num, Role) of
                {ok, LossRole, LogLoss, RadioNum} ->
                    Gain = format:val_to_gain([{BaseId, Num}], guild_marketplace),
                    case role_gain:do_notice(LossRole, Gain) of
                        {ok, NewRole} ->
                            case do_market(Id, Num, Name, Gid) of
                                ok ->
                                    log:log_gain(Gain ++ LogLoss, Role, NewRole, ?LS("公会宝库购买"), util:fbin("购买奖品资产id:~w 数量~w", [BaseId, Num])),
                                    NewRole1 = add_day_buy(BaseId, RadioNum, NewRole),
                                    {ok, NewRole1};
                                {false, Reason} ->
                                    {false, Reason}
                            end;
                        {false, #gain{msg = Msg}} ->
                            {false, Msg} ;
                        _ ->
                            {false, ?T("无法购买该商品")}
                    end;
                {false, Reason} ->
                    {false, Reason}
            end;
        {ok, #market_item{base_id = BaseId, attr = Attr, extra = Extra, holy_eqm_attr = HolyEqmAttr, score = Score}} ->
            case buy_loss(BaseId, Num, Role) of
                {ok, LossRole, LosLoss, RadioNum} ->
                    case item:make(BaseId, 0, Num) of
                        {ok, [Item]} ->
                            NewItem = Item#item{extra = Extra, attr = Attr, holy_eqm_attr = HolyEqmAttr, score = Score},
                            Gain = #gain{label = items_to_bag, val = [NewItem], flag = guild_marketplace},
                            case role_gain:do_notice(LossRole, [Gain]) of
                                {ok, NewRole} ->
                                    case do_market(Id, Num, Name, Gid) of
                                        ok ->
                                            log:log_gain([Gain] ++ LosLoss, Role, NewRole, ?LS("公会宝库购买"), util:fbin("购买奖品资产id:~w 数量~w", [BaseId, Num])),
                                            NewRole1 = add_day_buy(BaseId, RadioNum, NewRole),
                                            {ok, NewRole1};
                                        {false, Reason} ->
                                            {false, Reason}
                                    end;
                                {false, #gain{msg = Msg}} ->
                                    {false, Msg} ;
                                _ ->
                                    {false, ?T("无法购买该商品")}
                            end;
                        _ ->
                            {false, ?T("无法购买该商品")}
                    end;
                {false, Reason} ->
                    {false, Reason}
            end;
        {false, Reason} ->
            {false, Reason};
        _ ->
            {false, ?T("购买商品失败")}
    end;
buy_market(_, _, _) ->
    {false, ?T("你没有公会")}.

%% @doc 筛选过期时间给客户端，只要最小的过期时间
-spec screen_item(list(), list()) -> list().
screen_item([], OldItemList) ->
    OldItemList;
screen_item([Item = #market_item{end_time = EndTimeList, attr = Attr} | Rest], OldItemList) ->
    NewEndTimeList =
        case lists:keysort(2, EndTimeList) of
            [{Num, EndTime} | _] ->
                [{Num, EndTime}];
            _ ->
                []
        end,
    CliAttr = [{attr_data:atom_to_int(AttrType), util:uceil(Val * 1000)} || {AttrType, Val} <- Attr],
    NewItem = Item#market_item{end_time = NewEndTimeList, attr = CliAttr},
    screen_item(Rest, [NewItem | OldItemList]);
screen_item(_, OldItemList) ->
    OldItemList.
%%%===================================================================
%%% Internal functions
%%%===================================================================
%%检测出售条件
check_sell_cond(Id, Num, Storage, Role) ->
    do_check([id, item, market, time, day_time, guild, radio], Role, #{id => Id, num => Num, storage => Storage}).
do_check([], _, #{item := Item, gid := Gid, radio_num := RadioNum}) ->
    {ok, Item, Gid, RadioNum};
do_check([id | Rest], Role = #role{p_bag = Bag}, Args = #{id := Id, num := Num, storage := ?package_type_bag}) ->
    case package:find(by_id, Id, Bag) of
        false ->
            {false, ?T("物品不存在,无法使用")};
        {ok, #item{quantity = Q}} when Q < Num ->
            {false, ?T("物品数量不足, 无法使用")};
        {ok, Item = #item{}} ->
            do_check(Rest, Role, Args#{item => Item})
    end;
do_check([id | Rest], Role = #role{p_eqm = Bag}, Args = #{id := Id, num := Num, storage := ?package_type_eqm}) ->
    case package:find(by_id, Id, Bag) of
        false ->
            {false, ?T("物品不存在,无法使用")};
        {ok, #item{quantity = Q}} when Q < Num ->
            {false, ?T("物品数量不足, 无法使用")};
        {ok, Item = #item{}} ->
            do_check(Rest, Role, Args#{item => Item})
    end;
do_check([item | Rest], Role, Args = #{item := #item{base_id = BaseId}}) ->
    case item_data:get(BaseId) of
        #item_base{} ->
            do_check(Rest, Role, Args);
        _ ->
            {false, ?T("不存在该物品")}
    end;
do_check([time | Rest], Role, Args = #{item := Item}) ->
    case item:check_expire(Item) of
        true -> %% 过期
            {false, ?T("道具过期，使用失败")};
        _ ->
            case item:check_start(Item) of
                true ->
                    do_check(Rest, Role, Args);
                false ->
                    {false, ?T("未到开启时间, 无法提前使用")}
            end
    end;
do_check([market | Rest], Role, Args = #{item := #item{base_id = BaseId}}) ->
    case guild_marketplace_data:get_can_sell(BaseId) of
        ?true ->
            do_check(Rest, Role, Args);
        _ ->
            {false, ?T("该物品不能售卖")}
    end;
do_check([day_time | Rest], Role, Args) ->
    Time = var:get_var(Role, day, ?var_day_guild_marketplace_time, 0),
    MaxTime = ?guild_marketplace_sell_time,
    case Time < MaxTime of
        true ->
            do_check(Rest, Role, Args);
        _ ->
            {false, ?T("今天的放入次数已经用完咯~明天再来吧")}
    end;
do_check([guild | Rest], Role = #role{guild_bag = #guild_bag{pid = Pid, id = Gid, lev = GuildLev}}, Args) ->
    case is_pid(Pid) of
        true ->
            GuildLimitLev = ?open_lev,
            case GuildLev < GuildLimitLev of
                true ->
                    {false, ?T("公会等级不足")};
                _ ->
                    do_check(Rest, Role, Args#{gid => Gid})
            end;
        _ ->
            {false, ?T("你没有加入公会")}
    end;
do_check([radio | Rest], Role, Args = #{item := #item{base_id = BaseId}, num := Num}) ->
    case guild_marketplace_data:get_buy_radio(BaseId) of
        Radio when is_integer(Radio) andalso Radio> 0 ->
            case Num rem Radio =:= 0 of
                true ->
                    RadioNum = Num div Radio,
                    do_check(Rest, Role, Args#{radio_num => RadioNum});
                _ ->
                    {false, ?T("出售数量有误")}
            end;
        _ ->
            {false, ?T("该物品不能售卖")}
    end;
do_check(_, _, _) ->
    {false, ?T("参数错误")}.

%%放入商品
put_into_market(Gid, Item, Num, Name) ->
    case guild_marketplace:get_guild_marketplace_pid(Gid) of
        {ok, Pid} ->
            guild_marketplace:call(Pid, {put_into_market, Item, Num, Name});
        _ ->
            {false, ?T("找不到该公会宝库")}
    end.

%%购买商品检测条件
check_market(Id, Num, Gid) ->
    case guild_marketplace:get_guild_marketplace_pid(Gid) of
        {ok, Pid} ->
            guild_marketplace:call(Pid, {buy_market_check, Id, Num});
        _ ->
            {false, ?T("找不到该公会宝库")}
    end.

%%购买商品检测条件
do_market(Id, Num, Name, Gid) ->
    case guild_marketplace:get_guild_marketplace_pid(Gid) of
        {ok, Pid} ->
            guild_marketplace:call(Pid, {buy_market, Id, Num, Name});
        _ ->
            {false, ?T("找不到该公会宝库")}
    end.

%%出售商品时玩家资产变动
sell_loss_and_gain(Item = #item{base_id = BaseId}, Num, Storage, RadioNum, Role) ->
    Loss =
        case Storage of
            ?package_type_bag ->
                [#loss{label = item_id, val = [{Item#item.id, Num}], flag = guild_marketplace}];
            _ ->
                [#loss{label = eqm_item_id, val = [{Item#item.id, Num}], flag = guild_marketplace}]
        end,
    case role_gain:do(Role, Loss) of
        {ok, LossRole} ->
            case guild_marketplace_data:get_sell_price(BaseId) of
                GainList when is_list(GainList) ->
                    Expend = [{GainId, GainNum * RadioNum} || {GainId, GainNum} <- GainList],
                    Gain = format:val_to_gain(Expend, guild_marketplace),
                    case role_gain:do_notice(LossRole, Gain) of
                        {ok, NewRole} ->
                            {ok, NewRole, Loss ++ Gain};
                        {false, #gain{msg = Msg}} ->
                            {false, Msg} ;
                        _ ->
                            {false, ?T("该物品不能出售")}
                    end;
                _ ->
                    {false, ?T("该物品不能出售")}
            end;
        _ ->
            {false, ?T("道具数量不足")}
    end.

%%购买商品扣除资产
buy_loss(BaseId, Num, Role) ->
    case guild_marketplace_data:get_buy_price(BaseId) of
        LossList when is_list(LossList) ->
            case guild_marketplace_data:get_buy_radio(BaseId) of
                Radio when is_integer(Radio) andalso Radio> 0 ->
                    case Num rem Radio =:= 0 of
                        true ->
                            RadioNum = Num div Radio,
                            IsBuy =
                            case guild_marketplace_data:get_day_buy(BaseId) of
                                DayLimit when is_integer(DayLimit), DayLimit > 0 ->
                                    DayLimitList = var:get_var(Role, day, ?var_day_guild_marketplace_buy, []),
                                    NewBuyTime =
                                    case lists:keyfind(BaseId, 1, DayLimitList) of
                                        {BaseId, OldBuyTime} ->
                                            OldBuyTime + RadioNum;
                                        _ ->
                                            RadioNum
                                    end,
                                    case NewBuyTime =< DayLimit of
                                        true ->
                                            ?true;
                                        _ ->
                                            ?false
                                    end;
                                _ ->
                                    ?true
                            end,
                            case IsBuy =:= ?true of
                                true ->
                                    Expend = [{LossId, LossNum * RadioNum} || {LossId, LossNum} <- LossList],
                                    Loss = format:val_to_loss(Expend, guild_marketplace),
                                    case role_gain:do(Role, Loss) of
                                        {ok, NewRole} ->
                                            {ok, NewRole, Loss, RadioNum};
                                        {false, #loss{msg = Msg}} ->
                                            {false, Msg} ;
                                        _ ->
                                            {false, ?T("不能购买此商品")}
                                    end;
                                _ ->
                                    {false, ?T("该商品已到购买次数上限")}
                            end;
                        _ ->
                            {false, ?T("购买数量有误")}
                    end;
                _ ->
                    {false, ?T("该物品不能购买")}
            end;
        _ ->
            {false, ?T("不能购买此商品")}
    end.

%%购买后增加限购
add_day_buy(BaseId, RadioNum, Role) ->
    case guild_marketplace_data:get_day_buy(BaseId) of
        DayLimit when is_integer(DayLimit), DayLimit > 0 ->
            DayLimitList = var:get_var(Role, day, ?var_day_guild_marketplace_buy, []),
            NewDayLimitList =
                case lists:keyfind(BaseId, 1, DayLimitList) of
                    {BaseId, OldBuyTime} ->
                        NewBuyTime = OldBuyTime + RadioNum,
                        lists:keystore(BaseId, 1, DayLimitList, {BaseId, NewBuyTime});
                    _ ->
                        [{BaseId, RadioNum} | DayLimitList]
                end,
            NewRole = var:set_var(Role, day, ?var_day_guild_marketplace_buy, NewDayLimitList),
            NewRole;
        _ ->
            Role
    end.