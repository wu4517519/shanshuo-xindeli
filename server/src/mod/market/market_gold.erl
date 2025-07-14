%%%-------------------------------------------------------------------
%%% @author liwl <liwl@syg.com>
%%% @copyright (C) 2015, liwl
%%% @doc
%%%  金币市场功能
%%% @end
%%% Created :  4 Jun 2015 by liwl <liwl@syg.com>
%%%-------------------------------------------------------------------
-module(market_gold).

-behaviour(gen_server).

%% API
-export([
         get_items/2
         , get_items_by_catalg/2
         , buy/3
         , query_market_price/1
         , reload/0
         , sold/3
         , start_link/0
         , push_change_items/2
         , push_change_items_by_bid/2
         , change_margin/3
         , fill_item_price/1
         , query_fill_price/1
         , role_market_init/0
         , push_23520/1
         , buy_list/3
        ]).

%% gen_server callbacks
-export([init/1, handle_call/3, handle_cast/2, handle_info/2,
         terminate/2, code_change/3]).

%% Headers
-include("common.hrl").
-include("role.hrl").
-include("gain.hrl").
-include("item.hrl").
-include("assets.hrl").
-include("link.hrl").
-include("log.hrl").
-include("package.hrl").
-include("notice.hrl").
-include("market.hrl").
-include("market_gold.hrl").
-include("trigger.hrl").
-include("game_assets.hrl").
-include("var.hrl").

%% Marcos
-ifdef(debug).
-define(authorize, public).
-else.
-define(authorize, protected).
-endif.

-define(lookup(Tab, Key), case catch ets:lookup(Tab, Key) of [Obj] -> Obj; _ -> false end).
-define(set(Tab, Data), case catch ets:insert(Tab, Data) of true -> true; _ -> false end).
-define(unset(Tab, Key), case catch ets:delete(Tab, Key) of true -> true; _ -> false end).
-define(save(Tab, Data), case catch dets:insert(Tab, Data) of ok -> true; _ -> false end).
-define(delete(Tab, Key), case catch dets:delete(Tab, Key) of ok -> true; _ -> false end).

%% 兑换元宝
-define(exchange(GoldBind, Rate), util:ceil(GoldBind / Rate)).

%% 出售时，获取出售时的价格
-define(get_sold_calc_price(Extra, Data),
        case lists:keyfind(?item_extra_market_price, 1, Extra) of
            {?item_extra_market_price, Price, _Msg} -> Price;
            false -> Data
        end
       ).

%% 出售道具时限制等级条件提示
-define(sold_notice_open_lev(BaseId, OpenLev, Role),
    case item_data:get(BaseId) of
        #item_base{id = ItemId} ->
            Fmt = ?T("等级不足~ts级，~ts无法出售"),
            Args = [color:format({orange, OpenLev}), color:format({item, ItemId})],
            Text = util:fbin(Fmt, Args),
            notice:alert(Text);
        _ -> false
    end
).

%% 获得单位价格和起始价格
-define(get_unit_price(BaseId),
        case lookup(?item_tab, BaseId) of
            #market_gold_item{margin = DefineMargin, init_price = DefineInitPirce} ->
                if
                    DefineMargin >= ?more_margin -> % 额外增加消耗金币
                        DefineUnitPrice = calc_price(?more, BaseId, DefineInitPirce, DefineMargin),
                        DefineGoldPrice = #market_gold_price{base_id = BaseId, margin_type = ?more_margin, margin = DefineMargin, init_price = DefineInitPirce, buy_price = DefineUnitPrice},
                        {ok, DefineGoldPrice};
                    true ->
                        DefineUnitPrice = calc_price(?normal, BaseId, DefineInitPirce, DefineMargin),
                        DefineGoldPrice = #market_gold_price{base_id = BaseId, margin_type = ?normal_margin, margin = DefineMargin, init_price = DefineInitPirce, buy_price = DefineUnitPrice},
                        {ok, DefineGoldPrice}
                end;
            _  ->
                %% ?INFO("未找到金币市场数据，可能在商场中[Id:~w]", [BaseId]),
                false
        end
       ).

%% 获得单位基本价格（用于查询单物品价格）
-define(get_base_price(BaseId),
    case lookup(?item_tab, BaseId) of
        #market_gold_item{margin = DefineMargin, init_price = DefineInitPirce} ->
            DefineUnitPrice = calc_price(?normal, BaseId, DefineInitPirce, DefineMargin),
            DefineGoldPrice = #market_gold_price{base_id = BaseId, margin_type = ?normal_margin, margin = DefineMargin, init_price = DefineInitPirce, buy_price = DefineUnitPrice},
            {ok, DefineGoldPrice};
        _  ->
            %% ?INFO("未找到金币市场数据，可能在商场中[Id:~w]", [BaseId]),
            false
    end
).

-define(item_tab, market_gold_item_tab).
-define(change_tab, market_gold_change_tab).
-define(item_tab_path, "dets/market_gold_item.dets").
-define(max_margin, 1100).                      % 最大涨幅
-define(normal_margin, 1000).                   % 幅度初始值
-define(more_margin, 1100).                     % 超过此涨幅时购买，需消耗额外金币
-define(min_margin, 900).                       % 最低跌幅
-define(pcnt, 1000).                            % 比例分母
-define(sold_discount, 0.9).                % 出售默认折扣

%% 出售物品类型
-define(sold_type_normal, 1).                   % 出售正常物品
-define(sold_type_const, 2).                    % 出售固定折扣物品
-define(sold_type_invb, 3).                     % 出售隐藏物品
-define(sold_type_exchange, 4).                 % 出售转换物品

%% 其它宏
-define(more, 3).
-define(normal, 4).

%% 进程内部数据结构
-record(state, {
            %% 0点重置定时器
            reset_timer
            %% 平台名称
            , platform = ""
            %% 区号
            , zone_id = -1
           }
       ).

%% 计算出售价格
-record(calc_sold_price, {
          type = ?sold_type_normal
          , price = 0
          , discount = 0
          , exchange_base_id = 0
          , exchange_num = 0
          , is_margin = ?true
          , init_price = 0
          , cur_price = 0
          , cur_margin = 0
         }
       ).
%%{}).

%%%===================================================================
%%% API
%%%===================================================================
%% @doc 初始化
role_market_init() ->
    #m_market_gold{}.

%% @doc 启动金币市场进程，启动游戏服务时启动
start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

%% 金币市场重载
reload() ->
    gen_server:cast(?MODULE, reload),
    ok.

save(Tab, Data) ->
    ?set(Tab, Data),
    ?save(Tab, Data).

delete(Tab, Key) ->
    ?unset(Tab, Key),
    ?delete(Tab, Key).

lookup(Tab, Key) -> ?lookup(Tab, Key).

%% @doc 获取指定类别的市场数据
get_items([], Acc) -> Acc;
get_items([Id | Rest], Acc) ->
    case lookup(?item_tab, Id) of
        false -> get_items(Rest, Acc);
        Obj -> get_items(Rest, [Obj | Acc])
    end.
get_items_by_catalg(Catalg = ?market_gold_all, Role) ->
    Catalgs = [?market_gold_skill, ?market_gold_formation, ?market_gold_break, ?market_gold_other, ?market_gold_high_skill],
    Items = get_items_by_catalg(Catalgs, [], Role),
    {ok, {Catalg, Items}};
get_items_by_catalg(Catalg, Role) ->
    Ids = market_gold_data:get_catalg_items(Catalg),
    NewIds = check_show(Ids, Role,  #{}, []),
    Items = get_items(NewIds, []),
    {ok, {Catalg, Items}}.

get_items_by_catalg([], Acc, _Role) ->
    Acc;
get_items_by_catalg([Catalg| Rest], Acc, Role) ->
    Ids = market_gold_data:get_catalg_items(Catalg),
    NewIds = check_show(Ids, Role,  #{}, []),
    Items = get_items(NewIds, []),
    NewAcc = Items ++ Acc,
    get_items_by_catalg(Rest, NewAcc, Role).

%% 等级检查
check_show([], _Role,  _, List) -> lists:reverse(List);
check_show([{Id, OpenLev} | T], Role = #role{lev = Lev},  Args = #{}, List) ->
    NewList = case OpenLev =< Lev  of
        true ->
            [Id| List];
        _ ->
            List
    end,
    check_show( T, Role,  Args, NewList).

%% @doc 查询金币价格
query_market_price(BaseId) ->
    case ?get_base_price(BaseId) of
        {ok, #market_gold_price{buy_price = Price}} ->
            MarketPrice = #market_price{
                base_id = BaseId, price = Price,
                assets = ?assets_coin, source = ?item_buy_source_market_gold
            },
            {ok, MarketPrice};
        _False ->
            case market_gold_data:get_invisible_price(BaseId) of
                Price when is_integer(Price) ->
                    MarketPrice = #market_price{
                        base_id = BaseId, price = Price,
                        assets = ?assets_coin, source = ?item_buy_source_market_gold
                    },
                    {ok, MarketPrice};
                _ ->
                    case market_gold_data:get_exchange_item(BaseId) of
                        {ExchangBaseId, ExchangNum} ->
                            case lookup(?item_tab, ExchangBaseId) of
                                #market_gold_item{margin = Margin, init_price = InitPirce} ->
                                    UnitPrice = calc_price(?normal, ExchangBaseId, InitPirce, Margin),
                                    NewPrice = case market_gold_data:get_const_price(ExchangBaseId) of
                                                   ExchangDiscount when is_integer(ExchangDiscount) ->
                                                       util:floor(ExchangDiscount / 1000 * UnitPrice);
                                                   _ ->
                                                       util:floor(?sold_discount * UnitPrice)
                                               end,
                                    CalcPrice =
                                        #market_price{
                                            base_id = BaseId, price = NewPrice * ExchangNum,
                                            assets = ?assets_coin, source = ?item_buy_source_market_gold
                                        },
                                    {ok, CalcPrice};
                                _ ->
                                    false
                            end;
                        _ ->
                            false
                    end
            end
    end.


%% @doc 购买物品
buy(Role, BaseId, Num) ->
    case ?get_unit_price(BaseId) of
        {ok, GoldPrice} ->
            buy_gain(Role, BaseId, Num, GoldPrice);
        Rtn = {false, _} -> Rtn;
        _ -> false
    end.

%% @doc 批量购买
%% 只是用于处理自动材料补足时使用 会按市场当前价格购买 不会获得道具
-spec buy_list(#role{}, list(), bitstring()) -> {ok, #role{}} | false | {false, bitstring()}.
buy_list(Role, BuyList, LogType) ->
    case buy_gain_list(BuyList, 0, [], Role) of
        {ok, TotalPrice, _Items, Role1} ->
            Loss = #loss{label = coin, val = TotalPrice},
%%            Gain = #gain{label = items, val = Items},
            GL = [Loss],
            case role_gain:do(Role1, GL) of
                {ok, NRole} ->
                    case ?CALL(?MODULE, {buy, BuyList}) of
                        {ok, MarginAcc} ->
                            LogText = log_purchs_list_text(Loss, BuyList, MarginAcc),
                            log:save(market_gold, {NRole, LogText}),
                            NewRole = NRole,
                            push_change_items_list(NewRole),
                            push_23520(NewRole),
                            log:log_gain(GL, Role, NewRole, LogType, util:fbin("金币市场批量购买列表~w", [BuyList])),
                            {ok, NewRole};
                        {false, ErrMsg} -> {false, ErrMsg};
                        false -> false;
                        Err ->
                            ?ERR("购买同步调用错误:[~w]", [Err]),
                            false
                    end;
                {false, #gain{msg = Msg}} -> {false, Msg};
                {false, #loss{msg = Msg}} -> {false, Msg};
                _False -> false
            end;
        {false, Msg} ->
            {false, Msg};
        _ ->
            false
    end.

%% 检查道具是否限购
check_limit(Role = #role{lev = Lev}, BaseId, Num) ->
    %% 是否限购
    {LimitType, LimitNum, OpenLev} = case market_gold_data:get(BaseId) of
                    #market_gold_item_data{limit_type = LimitType1, limit_num = LimitNum1, open_lev = OpenLev1} ->
                        {LimitType1, LimitNum1, OpenLev1};
                    _ ->
                        {-1, 0, 999}
    end,
    case OpenLev =< Lev of
        true ->
            case LimitType of
                ?limit_none ->
                    {ok, Role};
                ?limit_day ->
                    HasNum = get_val(Role, day, BaseId),
                    NewNum = (HasNum + Num),
                    case NewNum =< LimitNum of
                        true ->
                            Role_1 = set_val(Role, day, BaseId, NewNum),
                            {ok, Role_1};
                        false ->
                            NMsg = util:fbin(?T("~ts每日限购~w个，请明天再来看看吧"), [color:format({item, BaseId}), LimitNum]),
                            {true, NMsg}
                    end;
                ?limit_week ->
                    HasNum = get_val(Role, week, BaseId),
                    NewNum = (HasNum + Num),
                    case NewNum =< LimitNum of
                        true ->
                            Role_1 = set_val(Role, week, BaseId, NewNum),
                            {ok, Role_1};
                        false ->
                            NMsg = util:fbin(?T("~ts每周限购~w个，请下周再来看看吧"), [color:format({item, BaseId}), LimitNum]),
                            {true, NMsg}
                    end;
                _ ->
                    {true, ?T("物品不存在")}
            end;
        _ ->
            NMsg = util:fbin(?T("等级不足，无法购买~ts"), [color:format({item, BaseId})]),
            {true, NMsg}
    end.


%% @doc 获得购买物品
buy_gain(Role = #role{pid = Pid}, BaseId, Num, #market_gold_price{margin_type = MarginType, init_price = InitPirce, buy_price = Price, margin = _CurMargin}) ->
    case check_limit(Role, BaseId, Num) of
        {true, NoticeMsg} -> 
            {false, NoticeMsg};
        {ok, Role1} ->
            case make_market_gold_item(BaseId, Num, Price) of
                {ok, Item} ->
                    LossMsg = util:fbin(?T("您的~ts不足"), [color:format({assets, ?assets_coin})]),
                    TotalPrice = Price * Num,
                    Loss = #loss{label = coin, val = TotalPrice, msg = LossMsg},
                    Gain = #gain{label = items_to_bag, val = [Item]},
                    GL = [Loss, Gain],
                    case role_gain:do_notice(Role1, GL) of
                        {ok, NRole} ->
                            case ?CALL(?MODULE, {buy, Pid, {BaseId, Num}}) of
                                {ok, {NewPrice, NewMargin}} ->
                                    LogArgs = {InitPirce, Price, NewPrice, NewMargin},
                                    LogText = log_purchs_text(Loss, Item, LogArgs),
                                    log:save(market_gold, {Role, LogText}),
                                    NewRole = role_trigger:fire(#evt_market_gold_buy{assets = coin, price = TotalPrice, num = Num}, NRole),
                                    push_23520(NewRole),
                                    log:log_gain(GL, Role, NewRole, ?log_market_gold, util:fbin("金币市场购买~w个~w", [Num, BaseId])),
                                    {ok, NewRole};
                                {false, ErrMsg} -> {false, ErrMsg};
                                false -> false;
                                Err ->
                                    ?ERR("购买同步调用错误:[~w]", [Err]),
                                    false
                            end;
                        {false, #gain{msg = Msg}} -> {false, Msg};
                        {false, #loss{msg = Msg}} -> {false, Msg};
                        _False -> false
                    end;
                false -> false
            end
    end.

buy_gain_list([], TotalPrice, Items, Role) ->
    {ok, TotalPrice, Items, Role};
buy_gain_list([{BaseId, Num} | Rest], TotalPrice, Items, Role = #role{pid = _Pid}) ->
    case ?get_unit_price(BaseId) of
        {ok, #market_gold_price{buy_price = Price}} ->
            case check_limit(Role, BaseId, Num) of
                {true, NoticeMsg} ->
                    {false, NoticeMsg};
                {ok, Role1} ->
                    case make_market_gold_item(BaseId, Num, Price) of
                        {ok, Item} ->
                            NewTotalPrice = TotalPrice + Price * Num,
                            NewItems = [Item | Items],
                            buy_gain_list(Rest, NewTotalPrice, NewItems, Role1);
                        false -> false
                    end
            end;
        Rtn = {false, _} -> Rtn;
        _ -> false
    end;
buy_gain_list([_|Rest], TotalPrice, Items, Role) ->
    buy_gain_list(Rest, TotalPrice, Items, Role).



%% @doc 生成金币市场物品
make_market_gold_item(BaseId, Num, Price) ->
    NewPrice = util:floor(?sold_discount * Price),
    case item:make(BaseId, 0, Num) of
        {ok, [Item]} ->
            NewItem = Item#item{
                extra = [{?item_extra_market_price, NewPrice, ""}
                    , {?item_extra_source, ?item_extra_val_source_market_gold, ""}
                    , {?item_extra_assest, ?item_extra_val_assest_gold, ""}
                ]
            },
            {ok, NewItem};
        false ->
            false
    end.

%% @doc 填充金币市场物品价格
fill_item_price(Item = #item{base_id = BaseId, extra = Extra}) ->
    case lists:keyfind(?item_extra_market_price, 1, Extra) of
        Tuple when is_tuple(Tuple) -> Item;
        _ ->
            case ?get_unit_price(BaseId) of
                {ok, #market_gold_price{buy_price = Price}} ->
                    NewPrice = util:floor(?sold_discount * Price),
                    AddExtra = [
                                {?item_extra_market_price, NewPrice, ""}
                                , {?item_extra_source, ?item_extra_val_source_market_gold, ""}
                                , {?item_extra_assest, ?item_extra_val_assest_gold, ""}
                               ],
                    NewExtra = AddExtra ++ Extra,
                    Item#item{extra = NewExtra};
                _ ->
                    case market_gold_data:get_invisible_price(BaseId) of
                        NewPrice when is_integer(NewPrice) ->
                            AddExtra = [
                                        {?item_extra_market_price, NewPrice, ""}
                                        , {?item_extra_source, ?item_extra_val_source_market_gold, ""}
                                        , {?item_extra_assest, ?item_extra_val_assest_gold, ""}
                                       ],
                            NewExtra = AddExtra ++ Extra,
                            Item#item{extra = NewExtra};
                        _ ->  %% 兑换物品
                            case get_exchange_price(BaseId) of
                                {true, BuyPrice} ->
                                    AddExtra = [
                                        {?item_extra_market_price, BuyPrice, ""}
                                        , {?item_extra_source, ?item_extra_val_source_market_gold, ""}
                                        , {?item_extra_assest, ?item_extra_val_assest_gold, ""}
                                    ],
                                    NewExtra = AddExtra ++ Extra,
                                    Item#item{extra = NewExtra};
                                _ ->
                                    Item
                            end
                    end
            end
    end.

%% 获取转换道具价格
get_exchange_price(BaseId) ->
    case market_gold_data:get_exchange_item(BaseId) of
        {ExchangBaseId, ExchangNum} ->
            case lookup(?item_tab, ExchangBaseId) of
                #market_gold_item{margin = Margin, init_price = InitPirce} ->
                    UnitPrice = calc_price(?normal, ExchangBaseId, InitPirce, Margin),
                    BuyPrice = case market_gold_data:get_const_price(ExchangBaseId) of
                        Discount when is_integer(Discount) ->
                            util:floor(Discount / 1000 * UnitPrice);
                        _False ->
                            util:floor(?sold_discount * UnitPrice)
                    end,
                    BuyPrice1 = round(BuyPrice * ExchangNum),
                    {true, BuyPrice1};
                _ ->
                    false
            end;
        _ ->
            false
    end.

%% @doc 查询填充价格
query_fill_price(BaseId) ->
    case ?get_unit_price(BaseId) of
        {ok, #market_gold_price{buy_price = Price}} ->
            case market_gold_data:get_const_price(BaseId) of
                Discount when is_integer(Discount) ->
                    util:floor(Discount / 1000 * Price);
                _False -> util:floor(?sold_discount * Price)
            end;
        _ ->
            case market_gold_data:get_invisible_price(BaseId) of
                NewPrice when is_integer(NewPrice) -> NewPrice;
                _ -> 0
            end
    end.

%% @doc 出售物品
sold(Role, Id, Num) ->
    Args = #{id => Id, num => Num},
    sold_flow([check, gain], Args, #{}, Role).

%% 检查出售物品的世界等级条件
check_open_lev(BaseId, Role = #role{lev = Lev}) ->
    case market_gold_data:get(BaseId) of
        #market_gold_item_data{open_lev = LimitOpenLev} when Lev >= LimitOpenLev ->
            true;
        #market_gold_item_data{open_lev = LimitOpenLev} ->
            ?sold_notice_open_lev(BaseId, LimitOpenLev, Role),
            false;
        _ ->
            case market_gold_data:get_invisible_open_lev(BaseId) of
                InvOpenLev when Lev >= InvOpenLev ->
                    true;
                InvOpenLev when is_integer(InvOpenLev) ->
                    ?sold_notice_open_lev(BaseId, InvOpenLev, Role),
                    false;
                _ ->
                    case market_gold_data:get_const_open_lev(BaseId) of
                        ConstOpenLev when Lev >= ConstOpenLev ->
                            true;
                        ConstOpenLev when is_integer(ConstOpenLev) ->
                            ?sold_notice_open_lev(BaseId, ConstOpenLev, Role),
                            false;
                        _False ->
                            case market_gold_data:get_exchange_open_lev(BaseId) of
                                ExgOpenLev when Lev >= ExgOpenLev ->
                                    true;
                                ExgOpenLev when is_integer(ExgOpenLev) ->
                                    ?sold_notice_open_lev(BaseId, ExgOpenLev, Role),
                                    false;
                                _False -> false
                            end
                    end
            end
    end.

%% 出售物品条件检查
sold_check_flow(Item = #item{base_id = BaseId, extra = _Extra}, Cache, Role) ->
    case lookup(?item_tab, BaseId) of
        #market_gold_item{margin = Margin} when Margin =< ?min_margin ->
            Text = util:fbin(?T("当前物品已下跌至~ts，无法继续出售"), [color:format({orange, ?T("10%")})]),
            notice:alert(Text),
            false;
        #market_gold_item{init_price = InitPirce, margin = Margin, cur_price = CurPrice} ->
            case market_gold_data:get_const_price(BaseId) of % 固定折扣物品
                Discount when is_integer(Discount) ->
                    Price1 = calc_price(?normal, BaseId, InitPirce, Margin),
                    NewPrice = util:floor(Price1 * Discount / 1000),
                    CalcPrice =
                    #calc_sold_price{
                        type = ?sold_type_const, is_margin = ?true,
                        discount = Discount, price = NewPrice,
                        init_price = InitPirce, cur_price = CurPrice,
                        cur_margin = Margin
                    },
                    {ok, Role, Cache#{item => Item, calc_price => CalcPrice}};
                _False ->                       % 非固定折扣
                    Price1 = calc_price(?normal, BaseId, InitPirce, Margin),
                    NewPrice = util:floor(Price1 * ?sold_discount),
                    CalcPrice =
                    #calc_sold_price{
                        type = ?sold_type_normal, is_margin = ?true,
                        price = NewPrice, init_price = InitPirce,
                        cur_price = CurPrice, cur_margin = Margin
                    },
                    {ok, Role, Cache#{item => Item, calc_price => CalcPrice}}
            end;
        false ->                                % 隐藏物品（只能出售，不能购买）
            case market_gold_data:get_invisible_price(BaseId) of
                SalePrice when is_integer(SalePrice) -> % 固定价格的隐藏物品
                    CalcPrice =
                    #calc_sold_price{
                        type = ?sold_type_invb, is_margin = ?false,
                        price = SalePrice
                    },
                    {ok, Role, Cache#{item => Item, calc_price => CalcPrice}};
                _False ->                       % 兑换物品
                    case market_gold_data:get_exchange_item(BaseId) of
                        {ExchangBaseId, ExchangNum} ->
                            case lookup(?item_tab, ExchangBaseId) of
                                #market_gold_item{margin = Margin, init_price = InitPirce} ->
                                    UnitPrice = calc_price(?normal, ExchangBaseId, InitPirce, Margin),
                                    NewPrice = case market_gold_data:get_const_price(ExchangBaseId) of
                                        ExchangDiscount when is_integer(ExchangDiscount) ->
                                            util:floor(ExchangDiscount / 1000 * UnitPrice);
                                        _False ->
                                            util:floor(?sold_discount * UnitPrice)
                                    end,
                                    CalcPrice =
                                    #calc_sold_price{
                                        type = ?sold_type_exchange, is_margin = ?false,
                                        price = NewPrice, exchange_num = ExchangNum,
                                        exchange_base_id = ExchangBaseId
                                    },
                                    {ok, Role, Cache#{item => Item, calc_price => CalcPrice}};
                                _ ->
                                    ?ERR("未找到金币市场数据[Id:~w]", [BaseId]),
                                    false
                            end;
                        _False ->
                            false
                    end
            end
    end.

sold_flow(check, #{id := Id}, Cache, Role = #role{p_bag = Bag}) ->
    case package:find(by_id, Id, Bag) of
        false ->
            notice:alert(?T("该物品不存在")),
            false;
%%        {ok, #item{bind = ?true}} -> false;
        {ok, Item = #item{base_id = BaseId}} ->
            case check_open_lev(BaseId, Role) of
                true ->
                    sold_check_flow(Item, Cache, Role);
                false ->
                    notice:alert(?T("等级不足，无法出售该物品")),
                    false
            end
    end;
sold_flow(
    gain,
    #{id := Id, num := Num},
    #{
         item := #item{base_id = BaseId},
         calc_price := CalcPrice = #calc_sold_price{
             is_margin = IsMargin, price = UnitPrice, type = Type,
             exchange_num = ExchangNum, cur_price = CurPrice, cur_margin = CurMargin
         }
     },
    Role
   ) ->
    PriceNum = case Type of
        ?sold_type_exchange -> ExchangNum * Num;
        _ -> Num
    end,
    TotalPrice = UnitPrice * PriceNum,
    Gain = #gain{label = coin, val = TotalPrice},
    GL = [#loss{label = item_id, val = [{Id, Num}], flag = del_marketgold}, Gain],
    case role_gain:do_notice(Role, GL) of
        {ok, NewRole} ->
            UpdateData =
            case IsMargin of
                ?true ->
                    case change_margin(sold, {BaseId, Num}, NewRole) of
                        {ok, RtnUpdateData} -> RtnUpdateData;
                        _ -> {CurPrice, CurMargin}
                    end;
                ?false ->
                    {CurPrice, CurMargin}
            end,
            LogText = log_sold_out_text({BaseId, Num}, CalcPrice, UpdateData),
            log:save(market_gold, {Role, LogText}),
            SoleEvt = #evt_market_coin_sold{base_id = BaseId, price = TotalPrice, num = Num},
            TrgRole = role_trigger:fire(SoleEvt, NewRole),
            notice:alert(?T("出售成功")),
            log:log_gain(GL, Role, TrgRole, ?log_market_gold, util:fbin("金币市场出售~w~w", [Num, BaseId])),
            {ok, TrgRole};
        _ ->
            notice:alert(?T("出售物品失败")),
            false
    end;
sold_flow([], _, _, Role) ->
    {ok, Role};
sold_flow([Step | Rest], Args, Cache, Role) ->
    case sold_flow(Step, Args, Cache, Role) of
        {ok, NewRole} ->
            sold_flow(Rest, Args, Cache, NewRole);
        {ok, NewRole, NewCache} ->
            sold_flow(Rest, Args, NewCache, NewRole);
        Rtn ->
            Rtn
    end.

%% @doc 通知改变幅度
change_margin(buy, Data, _Role) ->
    gen_server:cast(?MODULE, {buy_margin, Data});
change_margin(sold, Data, #role{pid = Pid}) ->
    ?CALL(?MODULE, {sold, Pid, Data});
change_margin(Label, Data, _Role) ->
    ?ERR("无法改变涨幅，未知的操作[Label:~w][Data:~w]", [Label, Data]),
    false.

get_buy_count(Role = #role{}) ->
    LimitDay = var:get_var(Role, five, ?var_day_five_market_gold_buy, []),
    LimitWeek = var:get_var(Role, week, ?var_week_market_gold_buy, []),
    LimitDay ++ LimitWeek.

push_23520(Role = #role{}) ->
    LimitData = get_buy_count(Role),
    role:pack_send(Role, 23520, {LimitData}).


%%%===================================================================
%%% gen_server callbacks
%%%===================================================================

init([]) ->
    ?INFO("金币市场正在启动:[~w]", [?MODULE]),
    process_flag(trap_exit, true),
    case catch load_item_data() of
        ok ->
            reload_data(),
            TRef = reset_timer(),
            ?INFO("金币市场启动完成:[~w]", [?MODULE]),
            Pltm = case sys_env:get(platform) of undefined -> ""; TmpPltm -> TmpPltm end,
            ZoneId = case sys_env:get(zone_id) of undefined -> 0; TmpZoneId -> TmpZoneId end,
            {ok, #state{reset_timer = TRef, platform = Pltm, zone_id = ZoneId}};
        {error, LoadErr} ->
            ?ERR("金币市场启动失败:[~w][Err:~w]", [?MODULE, LoadErr]),
            {stop, abnormal};
        Exit ->
            ?ERR("金币市场启动失败:[~w][Err:~w]", [?MODULE, Exit]),
            {stop, abnormal}
    end.

handle_call({buy, Pid, Data}, _From, State) -> % 单个购买
    Reply = update_bill_board(buy, Pid, Data, State),
    {reply, Reply, State};
handle_call({buy, Data}, _From, State) when is_list(Data) -> % 批量购买
    Reply = update_batch_bill_board(buy, Data, State),
    {reply, Reply, State};
handle_call({sold, Pid, Data}, _From, State) -> % 出售更新涨跌幅
    Reply = update_bill_board(sold, Pid, Data, State),
    {reply, Reply, State};
handle_call(reset, _From, State) ->
    Reply = refresh(),
    {reply, Reply, State};
handle_call(_Request, _From, State) ->
    {reply, false, State}.

handle_cast({buy_margin, Data}, State) when is_list(Data) -> % 更新涨跌幅
    catch update_batch_bill_board(buy, Data, State),
    {noreply, State};
handle_cast({got_list, Rid, Ids}, State) -> % 用户已更新新的市场数据
    update_got_list(Ids, Rid, []),
    {noreply, State};
handle_cast(reload, State) -> % 重载
    reload_data(),
    ?INFO("金币市场重载完成"),
    {noreply, State};
handle_cast(Msg, State) ->
    ?ERR("[~w]收到错误的消息:[~w]", [?MODULE, Msg]),
    {noreply, State}.

%% 0点重置
handle_info(reset, #state{reset_timer = TRef} = State) ->
    erlang:cancel_timer(TRef),
    refresh(),
    NewTRef = reset_timer(),
    ?INFO("0点重置金币市场完成"),
    {noreply, State#state{reset_timer = NewTRef}};
handle_info(_Info, State) ->
    ?ERR("[~w]收到错误的消息:[~w]", [?MODULE, _Info]),
    {noreply, State}.

terminate(Reason, State) ->
    clean(State),
    case Reason of
        normal -> ?INFO("金币市场正常关闭:[~w]", [?MODULE]);
        shutdown -> ?ERR("由Supervisor主动shutdown金币市场进程");
        _Unknow -> ?ERR("金币市场关闭异常:[Reason:~w]", [_Unknow])
    end,
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%%%===================================================================
%%% Internal functions
%%%===================================================================

%% @doc 载入金币市场物品的持久化数据
load_item_data() ->
    ?change_tab = ets:new(?change_tab, [set, named_table, ?authorize, {keypos, #market_gold_change_item.base_id}]),
    ?item_tab = ets:new(?item_tab, [set, named_table, ?authorize, {keypos, #market_gold_item.base_id}]),
    {ok, ?item_tab} = dets:open_file(?item_tab, [{file, ?item_tab_path}, {keypos, #market_gold_item.base_id}, {type, set}]),
    ?item_tab = dets:to_ets(?item_tab, ?item_tab),
    ok.

%% @doc 重载数据
reload_data() ->
    AllItems = market_gold_data:get_all_items(),
    ItemList = ets:tab2list(?item_tab),
    {AddItems, DelItems} = reload_data(ItemList, AllItems, [], []),
    [delete(?item_tab, Id) || Id <- DelItems],
    save(?item_tab, AddItems),
    garbage_collect(),
    ok.

reload_data([], OpenItems, DelItems, UpdateItems) ->
    AddItems =
        [
         #market_gold_item{
            id = Id, base_id = BaseId, stock = InitStock,
            cur_price = InitPirce, init_price = InitPirce, def_price = InitPirce,
            margin = ?pcnt, margin_acc = ?pcnt, init_stock = InitStock
           } ||
            #market_gold_item_data{
               id = Id, base_id = BaseId, init_price = InitPirce,
               init_stock = InitStock
            } <- OpenItems
        ],
    {UpdateItems ++ AddItems, DelItems};
reload_data(
  [
   Item = #market_gold_item{
       base_id = BaseId, def_price = PreDefPrice,
       margin = Margin, margin_acc = MarginAcc, init_price = PreInitPrice, cur_price = PreCurPrice
   } | Rest
  ],
  OpenItems, DelItems, UpdateItems
 ) ->
    case lists:keytake(BaseId, #market_gold_item_data.base_id, OpenItems) of
        false ->
            reload_data(Rest, OpenItems, [BaseId | DelItems], UpdateItems);
        {value, #market_gold_item_data{id = Id, init_price = PreDefPrice, min_price = MinPrice, max_price = MaxPrice}, RestOpenItems} -> % 未更改过初始配置价格
            InitPirce = erlang:max(erlang:min(PreInitPrice, MaxPrice), MinPrice),
            CurPrice = erlang:max(erlang:min(PreCurPrice, MaxPrice), MinPrice),
            NewItem = Item#market_gold_item{id = Id, init_price = InitPirce, cur_price = CurPrice},
            reload_data(Rest, RestOpenItems, DelItems, [NewItem | UpdateItems]);
        {value, #market_gold_item_data{id = Id, init_price = DefPirce, min_price = MinPrice, max_price = MaxPrice}, RestOpenItems} -> % 更改过初始配置价格
            InitPirce = erlang:max(MinPrice, erlang:min(MaxPrice, erlang:round(DefPirce * MarginAcc / ?pcnt))),
            CurPirce = erlang:max(MinPrice, erlang:min(MaxPrice, erlang:round(DefPirce * MarginAcc * Margin / (?pcnt * ?pcnt)))),
            NewItem = Item#market_gold_item{
                id = Id, init_price = InitPirce, cur_price = CurPirce,
                def_price = DefPirce
            },
            reload_data(Rest, RestOpenItems, DelItems, [NewItem | UpdateItems])
    end.

%% @doc 定时器，0点更新市场数据
reset_timer() ->
    Now = date:unixtime(),
    Time = date:unixtime({next_day, Now}),
    erlang:send_after((Time - Now) * 1000, self(), reset).

%% @doc 计算物品单价
calc_price(Type, #market_gold_item_data{min_price = MinPrice, max_price = MaxPrice}, InitPrice, Margin) ->
    CurPrice = calc_price(Type, InitPrice, Margin),
    erlang:max(MinPrice, erlang:min(MaxPrice, CurPrice));
calc_price(Type, BaseId, InitPrice, Margin) ->
    case market_gold_data:get(BaseId) of
        Data = #market_gold_item_data{} ->
            calc_price(Type, Data, InitPrice, Margin);
        _False ->
            ?ERR("未知的金币市场道具[BaseId:~w][False:~w]", [BaseId, _False]),
            calc_price(?more, InitPrice, Margin)
    end.
calc_price(?normal, InitPirce, Margin) ->
    erlang:round(InitPirce * (Margin / ?pcnt));
calc_price(?more, InitPirce, Margin) ->
    erlang:round(InitPirce * (Margin / ?pcnt) * 1.3).

%% @doc 退出前清理
clean(#state{reset_timer = TRef}) ->
    erlang:cancel_timer(TRef),
    util:close_dets(?item_tab).

%% 更新市场数据
refresh() ->
    List = ets:tab2list(?item_tab),
    NewList = refresh(List, []),
    save(?item_tab, NewList),
    garbage_collect(),
    {ok, NewList}.

refresh([], Acc) -> Acc;
refresh(
    [Item = #market_gold_item{
        base_id = Id, margin = Margin, margin_acc = MarginAcc,
        def_price = PreDefPrice, cur_price = CurPrice
     } | Rest],
    Acc
   ) ->
    case market_gold_data:get(Id) of
        #market_gold_item_data{
             init_stock = InitStock, init_price = DefPrice,
             min_price = MinPrice, max_price = MaxPrice
        } ->
            Base = ?pcnt * ?pcnt,
            CalcCurPrice =
                case DefPrice =:= PreDefPrice of
                    true -> CurPrice;
                    false -> erlang:round(DefPrice * MarginAcc * Margin / Base)
                end,
            NewCurPrice = erlang:min(erlang:max(CalcCurPrice, MinPrice), MaxPrice),
            NewMarginAcc = erlang:round(Margin * MarginAcc / ?pcnt),
            NewItem = Item#market_gold_item{
                stock = InitStock, init_stock = InitStock,
                margin = ?pcnt, margin_acc = NewMarginAcc,
                cur_price = NewCurPrice, init_price = NewCurPrice,
                def_price = DefPrice
            },
            refresh(Rest, [NewItem | Acc]);
        _False ->
            ?ERR("没有金币市场数据[baseId:~w][Err:~w]", [Id, _False]),
            delete(?item_tab, Id),
            refresh(Rest, Acc)
    end.

%% @doc 更新市场数据
update_bill_board(buy, Pid, {BaseId, Num}, State) ->
    case update_buy_bill_board(BaseId, Num, State) of
        {ok, Goods = #market_gold_item{margin = Margin, cur_price = CurPrice}} ->
            save(?item_tab, Goods),
            change_item(BaseId, Pid),
            {ok, {CurPrice, Margin}};
        _False -> false
    end;
update_bill_board(sold, Pid, {BaseId, Num}, _State) ->
    case lookup(?item_tab, BaseId) of
        Goods = #market_gold_item{init_price = InitPirce, cur_price = CurPrice, init_stock = InitStock, stock = Stock, margin = Margin} ->
            case market_gold_data:get(BaseId) of
                Data = #market_gold_item_data{max_price = MaxPrice, min_price = MinPrice, init_stock = CfgStock} ->
                    %% 如果当前价格已经达到最低价格，库存不再增加
                    NewStock = case CurPrice =< MinPrice of
                        true -> Stock;
                        false -> Stock + Num
                    end,

                    DefInitStock = case InitStock of
                                       0 -> CfgStock;
                                       _ -> InitStock
                                   end,
                    NewMargin = case MaxPrice =:= MinPrice of
                        true -> Margin;
                        false -> calc_margin(NewStock, DefInitStock)
                    end,
                    NewPrice = calc_price(?normal, Data, InitPirce, NewMargin),

                    ?DEBUG("价格：~w, 库存：~w, 起始库存：~w, 涨幅:~w", [NewPrice, NewStock, DefInitStock, NewMargin]),
                    NewGoods = Goods#market_gold_item{
                        stock = NewStock, margin = NewMargin, cur_price = NewPrice
                    },
%%                    log_server("出售", State, BaseId, Num, Goods, NewGoods),
                    save(?item_tab, NewGoods),
                    change_item(BaseId, Pid),
                    {ok, {NewPrice, NewMargin}};
                _False ->
                    ?ERR("无法找到金币市场物品[BaseId:~w][Err:~w]", [BaseId, _False]),
                    false
            end;
        _False ->
            ?ERR("无法找到金币市场物品[BaseId:~w][Err:~w]", [BaseId, _False]),
            false
    end.

%% @doc 批量更新市场数据
update_batch_bill_board(buy, Batch, State) ->
    case do_update_batch_bill_board(Batch, State, [], []) of
        {ok, MarginAcc} ->
            change_item(Batch),
            {ok, MarginAcc};
        _ ->
            false
    end.

do_update_batch_bill_board([], _State, Acc, MarginAcc) ->
    save(?item_tab, Acc),
    {ok, MarginAcc};
do_update_batch_bill_board([{BaseId, Num} | Rest], State, Acc, MarginAcc) ->
    case update_buy_bill_board(BaseId, Num, State) of
        {ok, Goods = #market_gold_item{margin = Margin, cur_price = Price}} ->
            NewMarginAcc = [{BaseId, Price, Margin} | MarginAcc],
            do_update_batch_bill_board(Rest, State, [Goods | Acc], NewMarginAcc);
        _False -> false
    end.

update_buy_bill_board(BaseId, Num, _State) ->
    case lookup(?item_tab, BaseId) of
        %% #market_gold_item{margin = Margin} when Margin >= ?max_margin -> % 涨停
        %%     {false, ?T("物品已涨停，无法购买")};
        Goods = #market_gold_item{init_price = InitPirce, cur_price = CurPrice, stock = Stock, init_stock = InitStock, margin = Margin} ->
            case market_gold_data:get(BaseId) of
                Data = #market_gold_item_data{max_price = MaxPrice, min_price = MinPrice, init_stock = CfgStock} ->
                    %% 当前价格超过配置最高价格，库存不再掉
                    NewStock = case CurPrice >= MaxPrice of
                        true -> Stock;
                        false -> Stock - Num
                    end,
                    DefInitStock = case CfgStock of
                                       0 -> CfgStock;
                                       _ -> InitStock
                                   end,
                    NewMargin = case MaxPrice =:= MinPrice of
                        true -> Margin;
                        false -> calc_margin(NewStock, DefInitStock)
                    end,
                    NewPrice = calc_price(?normal, Data, InitPirce, NewMargin),
                        
                    ?DEBUG("价格：~w, 库存：~w, 起始库存：~w, 涨幅:~w", [NewPrice, NewStock, DefInitStock, NewMargin]),
                    NewGoods = Goods#market_gold_item{
                        margin = NewMargin, cur_price = NewPrice, stock = NewStock
                    },
%%                    log_server("购买", State, BaseId, Num, Goods, NewGoods),
                    {ok, NewGoods};
                _False ->
                    ?ERR("无法找到金币市场物品[BaseId:~w][Err:~w]", [BaseId, _False]),
                    false
            end;
        _False ->
            ?ERR("无法找到金币市场物品[BaseId:~w][Err:~w]", [BaseId, _False]),
            false
    end.

%% 计算涨幅
calc_margin(_Stock, 0) -> ?max_margin; % 当起始库存为0时，说明起始库存重置未成功，直接设置到最高涨幅，不允许购买
calc_margin(Stock, InitStock) ->
    %% PcntStock = Stock / InitStock,
    case Stock >= InitStock of                      % 涨跌幅 = ( 当前存量 - 初始存量 ) / 初始存量 * 10%
        true ->                                 % 跌
            Margin = erlang:round((1 - (Stock - InitStock) / InitStock / 10) * ?pcnt),
            %% Margin = erlang:round((1 - (PcntStock - 1) / 10) * ?pcnt),
            case Margin >= ?min_margin of
                true -> Margin;
                false -> ?min_margin
            end;
        false ->                                % 涨
            Margin = erlang:round((1 + (InitStock - Stock) / InitStock / 10) * ?pcnt),
            %% Margin = erlang:round((1 + (1 - PcntStock) / 10) * ?pcnt),
            case Margin =< ?max_margin of
                true -> Margin;
                false -> ?max_margin
            end
    end.

change_item([]) ->
    ok;
change_item([{BaseId, _}| Rest]) ->
    case do_change_item(BaseId) of
        true -> change_item(Rest);
        _False ->
            ?ERR("金币市场无法找到物品[BaseId:~w]", [BaseId]),
            change_item(Rest)
    end;
change_item([_|Rest]) ->
    change_item(Rest).
change_item(BaseId, Pid) ->
    case do_change_item(BaseId) of
        true -> role:apply(async, Pid, {?MODULE, push_change_items_by_bid, [BaseId]});
        _False -> false
    end.

do_change_item(BaseId) ->
    case market_gold_data:get(BaseId) of
        #market_gold_item_data{catalg = C} ->
            case catch ets:lookup(?change_tab, BaseId) of
                [#market_gold_change_item{}] ->
                    ?set(?change_tab, #market_gold_change_item{base_id = BaseId, catalg = C});
                [] ->
                    ?set(?change_tab, #market_gold_change_item{base_id = BaseId, catalg = C});
                _ -> false
            end;
        _ -> false
    end.


push_change_items_list(Role = #role{}) ->
    push_change_items_list(Role, [?market_gold_skill, ?market_gold_formation, ?market_gold_break, ?market_gold_other, ?market_gold_high_skill]).
push_change_items_list(_Role = #role{}, []) ->
    ok;
push_change_items_list(Role = #role{}, [Catalg | Rest]) ->
    push_change_items(Role, Catalg),
    push_change_items_list(Role, Rest).
push_change_items(Role = #role{id = Rid}, Catalg )->
    case get_change_items(Role, Catalg) of
        {ok, []} -> ok;
        {ok, Items} ->
            Ids = [TmpBaseId || #market_gold_item{base_id = TmpBaseId} <- Items],
            gen_server:cast(?MODULE, {got_list, Rid, Ids}),
            role:pack_send(Role, 23518, {Items}),
            ok;
        _False -> ok
    end.
push_change_items_by_bid(Role = #role{id = Rid}, BaseId) ->
    case market_gold_data:get(BaseId) of
        #market_gold_item_data{catalg = Catalg} ->
            case get_change_items(Role, Catalg) of
                {ok, []} -> ok;
                {ok, Items} ->
                    Ids = [TmpBaseId || #market_gold_item{base_id = TmpBaseId} <- Items],
                    gen_server:cast(?MODULE, {got_list, Rid, Ids}),
                    role:pack_send(Role, 23518, {Items}),
                    ok;
                _False -> ok
            end;
        _False ->
            ?ERR("金币市场无法找到物品[BaseId:~w]", [BaseId]),
            ok
    end.

get_change_items(#role{id = Rid, lev = Lev}, Catalg ) ->
    Ms = [{#market_gold_change_item{catalg = '$1', _ = '_'}, [{'=:=','$1', Catalg}], ['$_']}],
    case catch ets:select(?change_tab, Ms) of
        List = [_ | _] ->
            Items = filter_change_items(List, Lev, Rid, []),
            {ok, Items};
        _False -> false
    end.

filter_change_items([], _Lev, _Rid, Acc) -> Acc;
filter_change_items([#market_gold_change_item{base_id = BaseId, got_list = GotList} | Rest], Lev, Rid, Acc) ->
    case market_gold_data:get(BaseId) of
        #market_gold_item_data{open_lev = OpenLev} when OpenLev =< Lev ->
            case catch ets:lookup(?item_tab, BaseId) of
                [Goods = #market_gold_item{}] ->
                    case lists:member(Rid, GotList) of
                        true ->
                            filter_change_items(Rest, Lev, Rid, Acc);
                        false ->
                            filter_change_items(Rest, Lev, Rid, [Goods | Acc])
                    end;
                _ ->
                    filter_change_items(Rest, Lev, Rid, Acc)
            end;
        _ ->
            filter_change_items(Rest, Lev, Rid, Acc)
    end.

update_got_list([], _Rid, Acc) ->
    ?set(?change_tab, Acc),
    ok;
update_got_list([Id | Rest], Rid, Acc) ->
    case catch ets:lookup(?change_tab, Id) of
        [Change = #market_gold_change_item{got_list = GotList}] ->
            update_got_list(Rest, Rid,[Change#market_gold_change_item{got_list = [Rid | GotList]} | Acc]);
        _ -> update_got_list(Rest, Rid, Acc)
    end.


%% @doc 获取5点清变量列表
get_val(Role, day) ->
    case var:get_var(Role, five, ?var_day_five_market_gold_buy, 0) of
        List when is_list(List) -> List;
        _ -> []
    end;
get_val(Role, week) ->
    case var:get_var(Role, week, ?var_week_market_gold_buy, 0) of
        List when is_list(List) -> List;
        _ -> []
    end;
get_val(List, EId) when is_list(List) ->
    list_util:keyfind(EId, List, 0).

%% @doc 获取商品的限购数量
get_val(Role=#role{}, Type, EId) ->
    List = get_val(Role, Type),
    get_val(List, EId).

%% @doc 设置限购数量
set_val(Role, day, List) ->
    var:set_var(Role, five, ?var_day_five_market_gold_buy, List);
set_val(Role, week, List) ->
    var:set_var(Role, week, ?var_week_market_gold_buy, List).

%% @doc 设置单个兑换商品限购数量
set_val(Role, Type, EId, Val) ->
    List = get_val(Role, Type),
    List2 = lists:keystore(EId, 1, List, {EId, Val}),
    set_val(Role, Type, List2).



%% @doc 系统记录日志
log_server(Title, Role, BaseId, Num, #market_gold_item{stock = OldStock, cur_price = OldPrice, margin = OldMargin}, #market_gold_item{stock = NewStock, cur_price = NewPrice, margin = NewMargin, init_price = InitPrice, init_stock = InitStock, margin_acc = MarginAcc}) ->
    ItemStr = item:attr(name, BaseId),
    %% 物品$$起始价格$$原价格$$新价格$$累计涨跌幅$$原涨跌幅$$新涨跌幅$$起始库存$$原库存$$新库存
    LogText = util:fbin(?LS("~ts物品~w个~ts$$~w$$~w$$~w$$~w$$~w$$~w$$~w$$~w$$~w"),
        [Title, Num, ItemStr, InitPrice, OldPrice, NewPrice, MarginAcc, OldMargin, NewMargin, InitStock, OldStock, NewStock]),
    log:save(market_gold, {Role, LogText}),
    ok.

%% @doc 购买日志
log_purchs_text(_Loss, #item{base_id = BaseId, quantity = Num}, {InitPirce, Price, CurPrice, Margin}) ->
    ItemStr = item:attr(name, BaseId),
    util:fbin(?LS("金币市场购买~w个~ts，起始价~w,购买价~w,当前价~w,幅度~w"),[Num, ItemStr, InitPirce, Price, CurPrice, Margin]).

%% @doc 批量购买日志
log_purchs_list_text(_Loss, BuyList, MarginAcc) ->
    util:fbin(?LS("金币市场批量购买~w，价格变化~w"),[BuyList, MarginAcc]).

%% @doc 出售日志
log_sold_out_text({BaseId, Num}, #calc_sold_price{type = Type, price = Price, discount = Discount, exchange_num = ExchangeNum, exchange_base_id = ExchangeBaseId, init_price = InitPirce}, {CurPrice, NewMargin}) ->
    ItemStr = item:attr(name, BaseId),
    case Type of
        ?sold_type_const ->
            util:fbin(?LS("金币市场出售~w个~ts，起始价~w,出售价~w,当前价~w,幅度~w,固定折扣~w"),[Num, ItemStr, InitPirce, Price, CurPrice, NewMargin, Discount]);
        ?sold_type_exchange ->
            util:fbin(?LS("金币市场出售~w个~ts，起始价~w,出售价~w,当前价~w,幅度~w,转换出售~w ~w个"),[Num, ItemStr, InitPirce, Price, CurPrice, NewMargin, ExchangeBaseId, ExchangeNum]);
        _ ->
            util:fbin(?LS("金币市场出售~w个~ts，起始价~w,出售价~w,当前价~w,幅度~w"),[Num, ItemStr, InitPirce, Price, CurPrice, NewMargin])
    end.
