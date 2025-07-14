%%%-------------------------------------------------------------------
%%% @author liwl <liwl@syg.com>
%%% @copyright (C) 2015, liwl
%%% @doc
%%% 银币市场
%%% <ol>
%%% <li>上架</li>
%%% <li>重新上架</li>
%%% <li>一键重新上架</li>
%%% <li>下架</li>
%%% <li>提现</li>
%%% <li>一键提现</li>
%%% <li>定时检查并回收玩家出售的物品</li>
%%% <li>开放摊位</li>
%%% </ol>
%%% @end
%%% Created : 14 Apr 2015 by liwl <liwl@syg.com>
%%%-------------------------------------------------------------------
-module(market_silver).

-behaviour(gen_server).

%% Headers
-include("common.hrl").
-include("role.hrl").
-include("link.hrl").
-include("item.hrl").
-include("notice.hrl").
-include("gain.hrl").
-include("log.hrl").
-include("package.hrl").
-include("trigger.hrl").
-include("timer.hrl").
-include("assets.hrl").
-include("market.hrl").
-include("market_silver.hrl").
-include("buff.hrl").

%% Marcos
-ifdef(debug).
-define(authorize, public).
-define(expired_time, 24 * 3600).          % 上架超时时间，1天
%% -define(expired_time, 15 * 60).                % 下架时间，15分钟
-else.
-define(authorize, protected).
-define(expired_time, 24 * 3600).          % 上架超时时间，1天
-endif.
%% -define(proc_opts, [{debug, [trace]}]).
-define(proc_opts, []).

%% 用于维护摊位数据
-define(silver_tab, market_silver_shop_tab). % 摆摊信息数据表(ets/dets)
-define(silver_tab_path, "dets/market_silver_shop.dets"). % 摆摊数据表文件位置(ets/dets)

%% 用于维护价格
-define(price_tab, market_silver_price_tab). % 商品基础价格数据表(ets/dets)
-define(price_tab_path, "dets/market_silver_price.dets"). % 商品基础价格数据表文件位置(ets/dets)

%% 数据表操作
-define(lookup(Tab, Key), catch ets:lookup(Tab, Key)).
-define(set(Tab, Data), catch ets:insert(Tab, Data)).
-define(unset(Tab, Key), catch ets:delete(Tab, Key)).
-define(save(Tab, Data), catch dets:insert(Tab, Data)).
-define(delete(Tab, Key), catch dets:delete(Tab, Key)).

%% 刷新操作类型
-define(free_refresh, 1).                       % 免费刷新
-define(refresh, 2).                            % 消耗类型
-define(get_refresh, 3).                        % 获取刷新数据

%% 物品出售状态
-define(goods_status_none, 0).                  % 未出售
-define(goods_status_mine, 1).                  % 自己已购买
-define(goods_status_theirs, 2).                % 已被他人购买
-define(goods_status_take_off, 3).              % 下架
-define(goods_status_false, 4).                 % 购买失败

%% 摊位物品状态
-define(cell_status_none, 0).                   % 未出售
-define(cell_status_sold, 1).                   % 已出售
-define(cell_status_abandon, 2).                % 废弃物品
-define(cell_status_draw, 5).                   % 可提现
-define(cell_status_timeout, 6).                % 超时

%% 一键操作类型
-define(one_click_on_sale, 1).                  % 一键上架
-define(one_click_draw, 2).                     % 一键提现

%% 其它的宏
-define(page_size, 10).                         % 每页大小
-define(page_num, 8).                           % 页面总数
-define(show_count, 10).                        % 显示的商品数
-define(refresh_cool_down, 180).                % 刷新冷却时间（180秒）
-define(silver_open_lev, 20).                   % 银币市场开放等级
-define(silver_max_recover, 50).                % 系统回收数量上限
-define(min_pcnt, 0.95).                        % 上架定价下界，95% 折扣
-define(max_pcnt, 1.05).                        % 上架定价上界，105%
-define(max_int_pcnt, 1300).                    % 上架定价上界（整型），200%
-define(recover_pcnt, 1.1).                     % 回收价格百分比
-define(max_free_cell_id, market_silver_data:get_const(silvermarket_booth)).  % 摊位免费最大Id
-define(max_cell_id, market_silver_data:get_const(silvermarket_boothnum)).    % 摊位最大Id
-define(refresh_cost, market_silver_data:get_const(silvermarket_cost)).       % 刷新消耗
-define(extra_coin, 0.1).                       % 手续费
-define(extra_gold, 0.2).                       % 手续费
-define(cell_timer, market_silver_cell_timer).  % 摊位定时器Id
-define(rand_num, 2).                           % 抽取个数
-define(market_silver_log_args, [loss, gain, id, platform, zone_id, name, cell_id, tax, cell]).
-define(max_not_quest_rf_count, 1).

%% 银币兑换元宝
-define(exchange(Coin, Rate),
        util:ceil(Coin / Rate)
       ).

%% 检查摊位超时状态
-define(check_cell_timeout_status(Status),
        case Expiry < Now of
            false -> Status;
            true -> ?cell_status_timeout
        end
       ).
-define(check_cell_timeout_status(Status, Now),
        case Expiry < Now of
            false -> Status;
            true -> ?cell_status_timeout
        end
       ).

%% 银币市场物品价格
-define(get_goods_price(ItemBaseId),
        case ?lookup(?price_tab, ItemBaseId) of
            [#market_silver_price{price = GoodsPrice}] ->
                {ok, GoodsPrice};
            [] ->
                ?DEBUG("未知银币市场物品[Id:~w]", [ItemBaseId]),
                false;
            _ -> false
        end
       ).

%% API
-export([start_link/0
         , init/0
         , login/1
         , logout/1
         , level_up/2
         , reload/0
         , on_sale/3
         , on_sale_again/4
         , get_refresh_goods/3
         , buy_n/4
         , take_off/2
         , draw/2
         , one_click/2
         , get_goods_price/1
         , open_cell/1
         , refresh/2
         , get_pages/3
         , get_pages/4
         , get_silver_shop/1
         , push_shop/1
         , push_ico_mark/1
         , check_cell_draw_status/1
         , recover_timeout/1
         , set_cell_timer/1
         , callback_recover_timeout/2
         , query_market_price/1
        ]).

%% gen_server callbacks
-export([init/1, handle_call/3, handle_cast/2, handle_info/2,
         terminate/2, code_change/3]).

%% Data Structrue
-record(state, {
            reset_timer                           % 12点重置定时器
            , recover_timer                       % 5点回收玩家超时道具定时器
            , platform = ""                       % 平台名称
            , zone_id = 0                         % 平台Id
           }
       ).

%%%===================================================================
%%% API
%%%===================================================================

%% @doc 启动银币市场
start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], ?proc_opts).

%% @doc 角色银币市场初始化
init() ->
    #m_market_silver{}.

%% @doc 初始化商店
init_shop(#role{id = Rid, pid = Pid, name = Name}) ->
    gen_server:cast(?MODULE, {init_shop, {Rid, Pid, Name}}).
server_init_shop({Rid, Pid, Name}) ->
    Shop = #market_silver_shop{rid = Rid, name = Name, pid = Pid, max_cell_id = ?max_free_cell_id, free_ids = lists:seq(1, ?max_free_cell_id), cells = []},
    save(?silver_tab, Shop).

%% @doc 修正摊位数据
revise_shop_cells(#role{id = Rid}) ->
    gen_server:cast(?MODULE, {revise_shop_cells, Rid}).
server_revise_shop_cells(Rid) ->
    case ?lookup(?silver_tab, Rid) of
        [Shop = #market_silver_shop{max_cell_id = MaxCellid}] ->
            case MaxCellid < ?max_free_cell_id of
                true ->
                    NewShop = server_revise_shop_cells(Shop, ?max_free_cell_id, ?max_free_cell_id),
                    save(?silver_tab, NewShop),
                    ok;
                _ ->
                    ok
            end;
        _ -> ok
    end.
server_revise_shop_cells(Shop = #market_silver_shop{max_cell_id = Count}, Count, MaxId) ->
    Shop#market_silver_shop{max_cell_id = MaxId};
server_revise_shop_cells(Shop = #market_silver_shop{free_ids = FreeIds}, Count, MaxId) ->
    server_revise_shop_cells(Shop#market_silver_shop{free_ids = [Count | FreeIds]}, Count - 1, MaxId).

%% @doc 登录时检查免费刷新
-spec login(#role{}) -> ok | {ok, #role{}}.
login(Role = #role{id = Rid, lev = _Lev}) ->
    NRole =
    case ?lookup(?silver_tab, Rid) of
        [Shop = #market_silver_shop{max_cell_id = MaxCellid}] ->
            case MaxCellid < ?max_free_cell_id of
                true ->
                    revise_shop_cells(Role),
                    case recover_timeout(Role, Shop) of
                        false -> set_cell_timer(Role, Shop);
                        ok -> Role
                    end;
                _ ->
                    case recover_timeout(Role, Shop) of
                        false -> set_cell_timer(Role, Shop);
                        ok -> Role
                    end
            end;
        _ ->
            init_shop(Role),
            Role
    end,
    {ok, NRole};
%%    case refresh(?free_refresh, Role) of
%%        {ok, NRole, _Rtn} ->
%%            {ok, NRole};
%%        false ->
%%            ok
%%    end;
login(_Role) -> ok.

%% @doc 退出
logout(#role{id = Rid}) ->
    gen_server:cast(?MODULE, {logout, Rid}),
    ok.

%% @doc 保存玩家登出时间
server_logout(Rid) ->
    Now = date:unixtime(),
    case ?lookup(?silver_tab, Rid) of
        [Shop] ->
            NewShop = Shop#market_silver_shop{last_logout = Now, pid = undefined},
            save(?silver_tab, NewShop);
        _ -> ok
    end.

%% @doc 根据角色等级开放银币市场
level_up(_OldRole, Role = #role{id = Rid}) ->
    case ?lookup(?silver_tab, Rid) of
        [#market_silver_shop{max_cell_id = MaxCellid}] ->
            case MaxCellid < ?max_free_cell_id of
                true ->
                    revise_shop_cells(Role),
                    {ok, Role};
                _ ->
                    {ok, Role}
            end;
        [_] -> {ok, Role};
        _ ->
            init_shop(Role),
            case refresh(?free_refresh, Role) of
                {ok, NRole, _Rtn} -> {ok, NRole};
                false -> {ok, Role}
            end
    end;
level_up(_OldRole, Role) -> {ok, Role}.

%% @doc 持久化数据
-spec save(Tab :: atom(), Data :: term()) -> boolean().
save(Tab, Data) ->
    case ?set(Tab, Data) of
        true ->
            case ?save(Tab, Data) of
                ok ->
                    true;
                _ ->
                    false
            end;
        _ -> false
    end.

%% @doc 删除持久化数据
-spec delete(Tab :: atom(), Key :: term()) -> boolean().
delete(Tab, Key) ->
    case ?unset(Tab, Key) of
        true ->
            case ?delete(Tab, Key) of
                ok ->
                    true;
                _ ->
                    false
            end;
        _ -> false
    end.

%% @doc 重载银币市场数据（不修改价格）
reload() ->
    gen_server:cast(?MODULE, reload),
    ok.

%% 上架
on_sale(From, {ItemId, Num, Percent, CellId}, Role) ->
    case Num =< 5 of
        true ->
            case check_unbind(From, ItemId, Num, Role) of
                {ok, Label, Item} ->
                    on_sale(Item, Num, Percent, CellId, Label, Role);
                False -> False
            end;
        false -> {false, ?T("同个摊位最多只能上架5个物品哟！")}
    end.

on_sale(Item = #item{base_id = ItemBaseId}, Num, Percent, CellId, Label, Role) ->
    case check_on_sale_cell(CellId, Role) of
        true ->
            case do_check_on_sale_price(ItemBaseId, Percent, Role) of
                {true, PrePrice} ->
                    do_on_sale(Item, Num, Label, PrePrice, Percent, CellId, Role);
                False -> False
            end;
        False -> False
    end.

%% @doc 检查物品是否绑定
check_unbind(From, ItemId, Num, #role{p_bag = PBag}) ->
    {Label, Unbind} =
        case From of
            ?package_type_bag ->
                {item_id, check_unbind(PBag, ItemId, Num)};
            _ -> {false, false}
        end,
    case Unbind of
        Item = #item{} -> {ok, Label, Item};
        False -> False
    end.

check_unbind(Package, ItemId, Num) ->
    case package:find(by_id, ItemId, Package) of
        {ok, Item = #item{quantity = Q}} when Q >= Num ->
            Item;
        {ok, #item{}} -> {false, ?T("上架物品数量不足")};
        _False -> {false, ?T("未找到相应物品")}
    end.

do_on_sale(Item = #item{id = ItemId, base_id = ItemBaseId, step = Step}, Num, Label, PrePrice, Percent, CellId, Role) ->
    Loss = [#loss{label = Label, val = [{ItemId, Num}], flag = del_marketsilver}],
    case role_gain:do(Role, Loss) of
        {ok, LossRole = #role{id = RoleId}} ->
            Attrs = [{?market_silver_item_step, Step}],
            case ?CALL(?MODULE, {on_sale, RoleId, {ItemBaseId, Num, PrePrice, Percent, CellId, Attrs}}) of
                ok ->
                    TimerRole = case set_cell_timer(LossRole) of
                                    {ok, SetTimerRole} ->
                                        SetTimerRole;
                                    _False ->
                                        LossRole
                                end,
                    on_sale_reply(Item, Num, PrePrice, CellId, TimerRole);
                {error, timeout} ->
                    ?INFO("上架处理超时，不回退角色损耗, 角色名:~w, 上架物品:{~w, ~w}", [Role#role.name, ItemId, Num]),
                    {ok, LossRole};
                _False -> false
            end;
        _ -> false
    end.

on_sale_reply(Item, Num, PrePrice, CellId, Role = #role{m_market_silver = MSilver}) ->
    push_shop(Role),
    FirstRole = Role#role{m_market_silver = MSilver#m_market_silver{is_first_on_sale = ?false}},
    NewRole = role_trigger:fire(#evt_market_silver_first_on_sale{}, FirstRole),
    LogText = log_on_sale_text(Item, Num, PrePrice, CellId),
    log:save(market_silver, {NewRole, LogText}),
    {ok, NewRole}.

%% @doc 检查上架摊位
check_on_sale_cell(CellId, #role{id = RoleId}) ->
    case ?lookup(?silver_tab, RoleId) of
        [#market_silver_shop{free_ids = []}] ->
            {false, ?T("没有空的摊位")};
        [#market_silver_shop{free_ids = FreeIds}] ->
            case lists:member(CellId, FreeIds) of
                true -> true;
                false -> {false, ?T("摊位已使用")}
            end;
        _ -> false
    end.

%% @doc 检查上架价格
do_check_on_sale_price(ItemBaseId, Percent, #role{lev = Lev}) ->
    case market_silver_data:get(ItemBaseId) of
%%        #market_silver_item_data{gain_label = gold} when Lev < 40 ->
%%            ItemName = item:attr(name, ItemBaseId),
%%            {false, util:fbin(?T("~ts需要达到40级才能上架"), [ItemName])};
        #market_silver_item_data{min_price = MinPrice, max_price = MaxPrice, open_lev = OpenLev} when OpenLev =< Lev ->
            case ?lookup(?price_tab, ItemBaseId) of
                [#market_silver_price{price = BasePrice}]  ->
                    Hund = 100,
                    MinPcntBool = Hund * ?min_pcnt =< Percent,
                    MaxPcntBool = Percent =< Hund * ?max_pcnt,
                    case  MinPcntBool andalso MaxPcntBool of
                        true ->
                            BasePrice1 = case MaxPrice =:= MinPrice of
                                true -> MinPrice;
                                false -> BasePrice
                            end,
                            Price = util:floor(BasePrice1 * Percent / Hund),
                            MaxPriceBool = Price =< MaxPrice,
                            MinPriceBool = Price >= MinPrice,
                            case MaxPriceBool andalso MinPriceBool of
                                true -> {true, Price};
                                _False ->
                                    Args = [item:attr(name, ItemBaseId), Percent],
                                    Msg = if
                                              MaxPriceBool =:= false ->
                                                  util:fbin(?T("~ts不能再贵了，无法按~w%上架"), Args);
                                              true ->
                                                  util:fbin(?T("~ts不能再便宜了，无法按~w%上架"), Args)
                                          end,
                                    {false, Msg}
                            end;
                        false ->
                            Args = [item:attr(name, ItemBaseId), Percent],
                            Msg = if
                                      MinPcntBool =:= false ->
                                          util:fbin(?T("~ts不能再便宜了，无法按~w%上架"), Args);
                                      true ->
                                          util:fbin(?T("~ts不能再贵了，无法按~w%上架"), Args)
                                  end,
                            {false, Msg}
                    end;
                _False ->
                    ?ERR("未找到物品[~w]价格", [ItemBaseId]),
                    false
            end;
        #market_silver_item_data{open_lev = OpenLev} ->
            ItemName = item:attr(name, ItemBaseId),
            {false, util:fbin(?T("~ts需要达到~w级才能上架"), [ItemName, OpenLev])};
        _False ->
            ?ERR("没有该银币市场配置数据[ItemBaseId:~w]", [ItemBaseId]),
            false
    end.

%% 重新上架
on_sale_again(CellId, Percent, Num, Role) ->
    case check_on_sale_again(CellId, Percent, Role) of
        {true, Cell = #market_silver_shop_cell{num = OldNum, sold_num = SoldNum, price = Price, item_base_id = ItemBaseId}, PrePrice} ->
            if
                Num =:= OldNum ->
                    do_on_sale_again(CellId, SoldNum, Price, Num, PrePrice, Cell, Percent, Role);
                Num < OldNum ->
                    case role_gain:do(Role, [#gain{label = item_base_id, val = [{ItemBaseId, ?true, OldNum - Num}]}]) of
                        {ok, GainRole} ->
                            %% package:push_item_info(add, Role, [{?package_type_bag, FreshList}]),
                            do_on_sale_again(CellId, SoldNum, Price, Num, PrePrice, Cell, Percent, GainRole);
                        {false, _} ->
                            {false, ?T("背包已满，无法重新上架")};
                        _Err ->
                            false
                    end;
                true ->
                    Text = util:fbin(?T("当前摊位上的物品数量不足~ts个"), [color:format({orange, Num})]),
                    {false, Text}
            end;
        {false, Msg} ->
            {false, Msg};
        false ->
            false
    end.

do_on_sale_again(CellId, 0, _Price, Num, PrePrice, Cell, Percent, Role = #role{id = Rid}) ->
    ServerRtn =
        case ?CALL(?MODULE, {on_sale, Rid, {CellId, PrePrice, Num, Percent}}) of
            ok ->
                set_cell_timer(Role);
            _False ->
                false
        end,
    case ServerRtn of
        {ok, NRole} ->
            NewRole = role_trigger:fire(#evt_market_silver_first_on_sale{}, NRole),
            push_shop(NewRole),
            notice:alert(NewRole, ?T("重新上架成功")),
            LogText = log_on_sale_again_text(Cell, Num, PrePrice),
            log:save(market_silver, {NewRole, LogText}),
            {ok, NewRole};
        _Unknow ->
            false
    end;
do_on_sale_again(CellId, SoldNum, Price, Num, PrePrice, Cell, Percent, Role = #role{id = Rid}) ->
    TotalPrice = SoldNum * Price,
    ExtraCoin = util:ceil(TotalPrice * ?extra_coin), % 手续费
    DiffCoin = TotalPrice - ExtraCoin,
    Gains = [#gain{label = silver_coin, val = DiffCoin}],
    case role_gain:do(Role, Gains) of
        {ok, NRole} ->
            ServerRtn =
                case ?CALL(?MODULE, {on_sale, Rid, {CellId, PrePrice, Num, Percent}}) of
                    ok ->
                        {ok, NRole};
                    {ok, _} ->
                        Timer = #timer{id = ?cell_timer, timeout = ?expired_time, m = ?MODULE, f = recover_timeout, a = []},
                        TimerRole = role_timer:set(Timer, NRole),
                        {ok, TimerRole};
                    _False ->
                        false
                end,
            case ServerRtn of
                {ok, NewRole} ->
                    Text = util:fbin(?T("重新上架成功，获得~ts，扣除手续费~ts"), [format:gain_text(Gains, NewRole), ExtraCoin]),
                    notice:alert(NewRole, Text),
                    push_shop(NewRole),
%%                    LogDrawText = log_draw_text(Cell, ExtraCoin, TotalPrice),
%%                    log:market(?log_market_silver, Role, NewRole, "提现", LogDrawText),
                    LogAgainText = log_on_sale_again_text(Cell, Num, PrePrice),
                    log:save(market_silver, {NewRole, LogAgainText}),
                    {ok, NewRole};
                _ ->
                    false
            end;
        _ ->
            false
    end.

check_on_sale_again(CellId, Percent, Role = #role{id = Rid}) ->
    case ?lookup(?silver_tab, Rid) of
        [#market_silver_shop{cells = []}] ->
            {false, ?T("物品无需重新上架")};
        [#market_silver_shop{cells = Cells}] ->
            case lists:keyfind(CellId, #market_silver_shop_cell.cell_id, Cells) of
                #market_silver_shop_cell{status = ?cell_status_abandon} ->
                    {false, ?T("此物品现已不允许在市场上出售，无法重新上架")};
                #market_silver_shop_cell{status = ?cell_status_sold} ->
                    {false, ?T("物品已售出，无需再次上架")};
                Cell = #market_silver_shop_cell{status = Status, item_base_id = ItemBaseId}
                    when Status =:= ?cell_status_none
                         orelse Status =:= ?cell_status_draw
                         orelse Status =:= ?cell_status_timeout ->
                    case do_check_on_sale_price(ItemBaseId, Percent, Role) of
                        {true, PrePrice} ->
                            {true, Cell, PrePrice};
                        Rtn ->
                            Rtn
                    end;
                _Err ->
                    {false, ?T("未找到可上架的物品")}
            end;
        _ ->
            ?ERR("未找到物品信息"),
            false
    end.

%% 根据已刷新物品的Id，获取已刷新物品数据
get_refresh_goods(Type, RefreshId, #role{m_market_silver = #m_market_silver{refresh = Refresh}}) ->
    case lists:keyfind(Type, 1, Refresh) of
        {Type, List} ->
            case lists:keyfind(RefreshId, #market_silver_refresh.id, List) of
                RefreshGoods = #market_silver_refresh{} ->
                    RefreshGoods;
                _Err ->
                    false
            end;
        _Err ->
            false
    end.

%% 购买
buy_n(Type, RefreshId, PurchsNum, Role = #role{}) ->
    case buy(Type, RefreshId, PurchsNum, Role) of
        {reply, Reply, NewRole} ->

            {reply, Reply, NewRole};
        Rtn -> Rtn
    end;
buy_n(_Type, _RefreshId, _PurchsNum, _Role) -> {false, ?T("暂时无法购买商品")}.

buy(Type, RefreshId, PurchsNum, Role = #role{id = Rid}) ->
    case get_refresh_goods(Type, RefreshId, Role) of
        #market_silver_refresh{seller_id = Rid} ->
            {false, ?T("这是您自己出售的物品")};
        #market_silver_refresh{status = ?goods_status_mine, num = Num} ->
            {reply, {Type, RefreshId, ?goods_status_mine, Num}, ?T("此物品已被您购买完啦")};
        #market_silver_refresh{status = ?goods_status_theirs, num = Num} ->
            {reply, {Type, RefreshId, ?goods_status_theirs, Num}, ?T("来晚了一步，物品已被他人购买啦")};
        #market_silver_refresh{status = ?goods_status_take_off, num = Num} ->
            {reply, {Type, RefreshId, ?goods_status_theirs, Num}, ?T("来晚了一步，该道具已售罄")};
        RefreshGoods = #market_silver_refresh{cell_id = 0, num = Num} when Num >= PurchsNum -> % 购买系统物品
            buy_system(RefreshGoods, Type, PurchsNum, Role);
        RefreshGoods = #market_silver_refresh{
            status = ?goods_status_none, cell_id = CellId, seller_id = SellerId
        } when CellId > 0 ->
            case buy_seller(CellId, SellerId, PurchsNum, Role) of
                {ok, RestNum, NRole} ->
                    Status =
                        case RestNum > 0 of
                            true -> ?goods_status_none;
                            false -> ?goods_status_mine
                        end,
                    NewRefreshGoods = RefreshGoods#market_silver_refresh{status = Status, num = RestNum},
                    NewRole = replace_refresh_goods(NRole, Type, NewRefreshGoods),
                    {reply, {Type, RefreshId, Status, RestNum}, NewRole};
                {false, ?goods_status_theirs} ->
                    NewRefreshGoods = RefreshGoods#market_silver_refresh{status = ?goods_status_theirs},
                    NewRole = replace_refresh_goods(Role, Type, NewRefreshGoods),
                    {reply, {Type, RefreshId, ?goods_status_theirs, 0}, ?T("来晚了一步，该道具已售罄"), NewRole};
                {false, ?goods_status_take_off} ->
                    NewRefreshGoods = RefreshGoods#market_silver_refresh{status = ?goods_status_take_off},
                    NewRole = replace_refresh_goods(Role, Type, NewRefreshGoods),
                    {reply, {Type, RefreshId, ?goods_status_theirs, 0}, ?T("来晚了一步，该道具已售罄"), NewRole};
                {false, Int} when is_integer(Int) ->
                    {reply, {Type, RefreshId, ?goods_status_false, 0}, ?T("来晚了一步，该道具已售罄")};
                {false, Msg} ->
                    {false, Msg};
                false ->
                    {false, ?T("来晚了一步，该道具已售罄")}
            end;
        _False ->
            {false, ?T("来晚了一步，该道具已售罄")}
    end.

%% @doc 替换玩家刷新列表里的物品
replace_refresh_goods(
  Role = #role{m_market_silver = MMarketSilver = #m_market_silver{refresh = Refresh}},
  Type,
  RefreshGoods = #market_silver_refresh{id = Id}
 ) ->
    case lists:keytake(Type, 1, Refresh) of
        {value, {Type, List}, RestRefresh} ->
            NewList = lists:keystore(Id, #market_silver_refresh.id, List, RefreshGoods),
            NewRefresh = [{Type, NewList} | RestRefresh],
            NewMSilver = MMarketSilver#m_market_silver{refresh = NewRefresh},
            Role#role{m_market_silver = NewMSilver};
        false ->
            Role
    end.

%% @doc 购买系统默认商品
buy_system(
  RefreshGoods = #market_silver_refresh{
      id = RefreshId, item_base_id = ItemBaseId, num = Num, price = Price
  },
  Type, PurchsNum, Role
 ) ->
    {GainLabel, LossMsg} =
        case market_silver_data:get(ItemBaseId) of
            #market_silver_item_data{gain_label = gold} ->
                {gold, ?T("钻石不足，无法购买")};
            #market_silver_item_data{gain_label = silver_coin} ->
                {silver_coin, ?T("银币不足，无法购买")};
            _False ->
                {silver_coin, ?T("银币不足，无法购买")}
        end,
    Discount = 0,
    Price1 = util:ceil(Price * (1000 - Discount) / 1000),
    TotalPrice = util:ceil(Price1 * PurchsNum),
    Loss = [#loss{label = GainLabel, val = TotalPrice, msg = LossMsg}],
    case role_gain:do(Role, Loss) of
        {ok, LossRole} ->
            Items = [{ItemBaseId, ?true, PurchsNum}],
            Gain = [#gain{label = item_base_id, val = Items}],
            case role_gain:do_notice(LossRole, Gain) of
                {ok, NRole} ->
                    RestNum = Num - PurchsNum,
                    Status =
                        case RestNum > 0 of
                            true ->
                                ?goods_status_none;
                            false ->
                                ?goods_status_mine
                        end,
                    NewRefreshGoods = RefreshGoods#market_silver_refresh{num = RestNum, status = Status},
                    FireRole = role_trigger:fire(#evt_market_silver_buy{num = PurchsNum, price = TotalPrice}, NRole),
                    NewRole = replace_refresh_goods(FireRole, Type, NewRefreshGoods),
                    record_recover_timeout(ItemBaseId, PurchsNum),
                    LogText = log_purchs_text(default, Loss, {ItemBaseId, PurchsNum}),
                    log:save(market_silver, {NewRole, LogText}),
                    log:log_gain(Loss ++ Gain, Role, NewRole, ?log_market_silver, util:fbin("银币市场购买~w~w", [PurchsNum, ItemBaseId])),
                    {reply, {Type, RefreshId, Status, RestNum}, NewRole};
                {false, _} ->
                    {false, ?T("背包已满，请先整理背包")};
                _ ->
                    false
            end;
        {false, #loss{msg = Msg}} ->
            {false, Msg};
        _ ->
            {false, ?T("银币不足")}
    end.

%% @doc 购买卖家物品
buy_seller(
    #market_silver_shop_cell{cell_id = CellId, item_base_id = ItemBaseId, system_price = SysPrice, price = OldPrice},
    #market_silver_shop{rid = SellerId, name = SellerName},
    PurchsNum, Role
   ) ->
    {GainLabel, LossMsg} =
        case market_silver_data:get(ItemBaseId) of
            #market_silver_item_data{gain_label = gold} ->
                {gold, ?T("钻石不足，无法购买")};
            _NotFound ->
                {silver_coin, ?T("银币不足，无法购买")}
        end,
    Price = case SysPrice =:= 0 of
                true ->
                    calc_system_price(OldPrice);
                false -> SysPrice
            end,
    Discount = 0,   %% 可用作每日运势buff的扩展
    Price1 = util:ceil(Price * (1000 - Discount) / 1000),
    TotalPrice = util:ceil(Price1 * PurchsNum),
    Loss = [#loss{label = GainLabel, val = TotalPrice, msg = LossMsg}],
    case role_gain:do(Role, Loss) of
        {ok, LossRole = #role{id = Rid}} ->
            Items = [{ItemBaseId, ?true, PurchsNum}],
            Gain = [#gain{label = item_base_id, val = Items}],
            case role_gain:do_notice(LossRole, Gain) of
                {ok, NRole} ->
                    case ?CALL(?MODULE, {buy, Rid, {CellId, SellerId, PurchsNum}}) of
                        {ok, RestNum} ->
                            LogText = log_purchs_text({SellerId, SellerName, CellId}, Loss, {ItemBaseId, PurchsNum}),
                            NewRole = role_trigger:fire(#evt_market_silver_buy{num = PurchsNum, price = TotalPrice}, NRole),
                            log:save(market_silver, {NewRole, LogText}),
                            log:log_gain(Loss ++ Gain, Role, NewRole, ?log_market_silver, util:fbin("银币市场购买~w~w", [PurchsNum, ItemBaseId])),
                            {ok, RestNum, NewRole};
                        Rtn = {false, _Msg} ->
                            Rtn;
                        false ->
                            false
                    end;
                {false, #gain{msg = Msg}} ->
                    {false, Msg};
                _ ->
                    false
            end;
        {false, #loss{msg = Msg}} ->
            {false, Msg};
        _False ->
            false
    end;
buy_seller(
  CellId, SellerId, PurchsNum,
  Role = #role{m_market_silver = #m_market_silver{refresh_time = RefreshTime}}
 ) ->
    case ?lookup(?silver_tab, SellerId) of
        [Shop = #market_silver_shop{cells = Cells}] ->
            Now = date:unixtime(),
            case lists:keyfind(CellId, #market_silver_shop_cell.cell_id, Cells) of
                #market_silver_shop_cell{status = ?cell_status_sold} ->
                    {false, ?goods_status_theirs};
                #market_silver_shop_cell{status = ?cell_status_none, expiry = Timeout} when Now >= Timeout ->
                    {false, ?goods_status_take_off};
                Cell = #market_silver_shop_cell{status = Status, num = Num, expiry = Timeout} when
                      RefreshTime - ?refresh_cool_down + ?expired_time >= Timeout % 玩家刷新时间 >= 该物品的上架时间
                      andalso RefreshTime - ?refresh_cool_down < Timeout % 玩家刷新时间 < 超时时间
                      andalso (Status =:= ?cell_status_none orelse Status =:= ?cell_status_draw) % 摊位状态
                      andalso Num >= PurchsNum  -> % 购买数量
                    buy_seller(Cell, Shop, PurchsNum, Role);
                #market_silver_shop_cell{} ->
                    {false, ?goods_status_take_off};
                _False ->
                    false
            end;
        _False ->
            false
    end.


%% @doc 下架
take_off(CellId, Role = #role{id = Rid, pid = Pid}) ->
    case get_cell(CellId, Role) of
        {ok, #market_silver_shop_cell{status = ?cell_status_sold}} ->
            draw(CellId, Role);
        {ok, #market_silver_shop_cell{status = ?cell_status_draw}} ->
            role:apply(async, Pid, {?MODULE, push_shop, []}),
            false;
        {ok, Cell = #market_silver_shop_cell{status = Status, item_base_id = ItemBaseId, num = Num }}
            when Status =:= ?cell_status_none orelse Status =:= ?cell_status_timeout orelse Status =:= ?cell_status_abandon ->
            ?DEBUG("位置:~w, 物品ID:~w, 数量:~w", [CellId, ItemBaseId, Num]),
            Items = [{ItemBaseId, ?true, Num }],
            Gain = [#gain{label = item_base_id, val = Items}],
            case role_gain:do(Role, Gain) of
                {ok, NR} ->
                    case ?CALL(?MODULE, {take_off, Rid, {CellId}}) of
                        {ok, {_ReplyId, ReplyNum}} ->
                            ?DEBUG("=========物品下架, BaseId:~w, Num:~w", [_ReplyId, ReplyNum]),
                            NRole = case Num > ReplyNum of
                                true -> 
                                    Loss = format:val_to_loss([{ItemBaseId, Num - ReplyNum}]),
                                    case role_gain:do(NR, Loss) of
                                        {ok, NR1} -> 
                                            ?INFO("铜币市场，角色名~ts, 物品~w，角色增加物品数量~w, 下架数量~w, 自动扣除数量~w", [NR#role.name, ItemBaseId, Num, ReplyNum, Num - ReplyNum]),
                                            NR1;
                                        {false, _Reason} -> NR;
                                        _ -> NR 
                                    end;
                                _ ->
                                    NR
                            end,
                            push_shop(NRole),
                            push_take_off(NRole, {CellId, ?true}),
                            NewRole =
                                case set_cell_timer(NRole) of
                                    {ok, TimerRole} ->
                                        TimerRole;
                                    _Ok ->
                                        role_timer:del(?cell_timer, NRole)
                                end,
                            LogText = log_take_off_text(Cell, {ItemBaseId, Num}),
                            log:save(market_silver, {NRole, LogText}),
                            {ok, NewRole};
                        {error, timeout} ->
                            ?INFO("物品下架超时，角色名:~w, 物品:{~w, ~w}", [NR#role.name, ItemBaseId, Num]),
                            {ok, NR};
                        {false, ?cell_status_sold} ->
                            push_take_off(NR, {CellId, ?false}),
                            {false, ?cell_status_sold};
                        _Reply ->
                            false
                    end;
                {false, #gain{msg = Msg}} ->
                    {false, Msg};
                _Fail ->
                    ok
            end;
        _False ->
            false
    end.

%% 提取摊位收益
draw(CellId, Role = #role{id = Rid}) ->
    case ?lookup(?silver_tab, Rid) of
        [#market_silver_shop{cells = Cells}] ->
            case lists:keyfind(CellId, #market_silver_shop_cell.cell_id, Cells) of
                Cell = #market_silver_shop_cell{} ->
                    do_draw(Cell, Role);
                _ -> false
            end;
        _ -> false
    end.

do_draw(Cell = #market_silver_shop_cell{cell_id = CellId, item_base_id = ItemBaseId}, Role = #role{id = Rid}) ->
    case ?CALL(?MODULE, {draw, Rid, {CellId}}) of
        {ok, #market_silver_draw_item{num = 0}} -> {false, ?T("该摊位物品还未被购买，无法提现")};
        {ok, DrawItem = #market_silver_draw_item{price = Price, num = SoldNum}} ->
            GainVal = Price * SoldNum,
            _Format = ?T("提现成功，扣除手续费~ts，获得~ts"),
            {GainLabel, Fee, NewGainVal, _FormatArgs} =
                case market_silver_data:get(ItemBaseId) of
                    #market_silver_item_data{gain_label = gold} ->
                        GoldFee1 = erlang:max(util:ceil(GainVal * ?extra_gold), 1), % 手续费
                        GoldFee = calc_pray_discount_draw(Role, GoldFee1),
                        GainGold = GainVal - GoldFee,
                        GoldFmtArgs = [{assets_1, ?assets_gold, GoldFee}, {assets_1, ?assets_gold, GainGold}],
                        {gold, GoldFee, GainGold, GoldFmtArgs};
                    _Other ->
                        CoinFee1 = util:ceil(GainVal * ?extra_coin), % 手续费
                        CoinFee = calc_pray_discount_draw(Role, CoinFee1),
                        GainCoin = GainVal - CoinFee,
                        CoinFmtArgs = [{assets_1, ?assets_silver_coin, CoinFee}, {assets_1, ?assets_silver_coin, GainCoin}],
                        {silver_coin, CoinFee, GainCoin, CoinFmtArgs}
                end,
            Gain = [#gain{label = GainLabel, val = NewGainVal}],
            case role_gain:do_notice(Role, Gain) of
                {ok, NRole} ->
                    SoldEvt = #evt_market_silver_sold{assets = [{GainLabel, NewGainVal}], sold_items = [DrawItem]},
                    SoldFireRole = role_trigger:fire(SoldEvt, NRole),
                    NewRole = SoldFireRole,
                    push_shop(NewRole),
                    push_draw(NewRole, {CellId, ?true}),
                    LogText = log_draw_text(Cell, Fee, NewGainVal),
                    log:save(market_silver, {NewRole, LogText} ),
                    log:log_gain(Gain, Role, NewRole, ?log_market_silver, ?LS("金币提现")),
                    {ok, NewRole};
                _ -> false
            end;
        false -> false
    end.

calc_pray_discount_draw(_Role, Fee) ->
    Value = 0,
    util:ceil(Fee * (1000 - Value) / 1000).


%% @doc 提现损益数据
draw_gain([], CoinFee, Coin, GoldFee, Gold, Logs, _Role) ->
    {util:ceil(CoinFee), util:ceil(Coin), util:ceil(GoldFee), util:ceil(Gold), Logs};
draw_gain(
    [#market_silver_draw_item{
          base_id = BaseId, price = Price, num = Num,
          cell_id = CellId, attrs = Attrs, rest = RestNum
     } | Rest],
    CoinFee, Coin, GoldFee, Gold, Logs, Role
   ) ->
    case market_silver_data:get(BaseId) of
        #market_silver_item_data{gain_label = gold} ->
            Total = Price * Num,
            AddFee1 = Total * ?extra_gold, % 手续费
            AddFee = calc_pray_discount_draw(Role, AddFee1),
            GainGold = Total - AddFee,
            Log = #{
                base_id => BaseId, label => gold, price => Price,
                num => Num, fee => AddFee, gain_val => GainGold,
                attrs => Attrs, cell_id => CellId, rest => RestNum
            },
            draw_gain(Rest, CoinFee, Coin, GoldFee + AddFee, Gold + GainGold, [Log | Logs], Role);
        _Other ->
            Total = Price * Num,
            AddFee1 = Total * ?extra_coin, % 手续费
            AddFee = calc_pray_discount_draw(Role, AddFee1),
            GainCoin = Total - AddFee,
            Log = #{
                base_id => BaseId, label => silver_coin, price => Price, num => Num,
                fee => AddFee, gain_val => GainCoin, attrs => Attrs,
                cell_id => CellId, rest => RestNum
            },
            draw_gain(Rest, CoinFee + AddFee, Coin + GainCoin, GoldFee, Gold, [Log | Logs], Role)
    end.

%% 一键操作
one_click(Type = ?one_click_draw, Role = #role{id = Rid}) ->
    case ?CALL(?MODULE, {one_click, Rid, {Type}}) of
        {ok, []} -> {false, ?T("没有摊位可以提现")};
        {ok, GainAcc} ->
            {Loss, Gain, Logs} =
                case draw_gain(GainAcc, 0, 0, 0, 0, [], Role) of
                    {0, _, GoldFee, Gold, RtnLogs} ->
                        LossGold = [#loss{label = gold, val = GoldFee}],
                        GainGold = [#gain{label = gold, val = Gold}],
                        {LossGold, GainGold, RtnLogs};
                    {CoinFee, Coin, 0, _, RtnLogs} ->
                        LossCoin = [#loss{label = silver_coin, val = CoinFee}],
                        GainList = [#gain{label = silver_coin, val = Coin}],
                        {LossCoin, GainList, RtnLogs};
                    {CoinFee, Coin, GoldFee, Gold, RtnLogs} ->
                        LossCoin = [#loss{label = silver_coin, val = CoinFee}, #loss{label = gold, val = GoldFee}],
                        GainList = [#gain{label = silver_coin, val = Coin}, #gain{label = gold, val = Gold}],
                        {LossCoin, GainList, RtnLogs}
                end,
            LossTag = ?T("扣除手续费"),
            Msg = format:gain_text(Loss ++ Gain, #gain_loss_opts{loss_tag = LossTag}, Role),
            role:send_buff_begin(),
            case role_gain:do_notice(Role, Gain) of
                {ok, NRole} ->
                    GainAssets = draw_assets_evts(Gain, []),
                    %% GainFireRole = role_trigger:fire(GainEvts, NRole),
                    SoldEvt = #evt_market_silver_sold{assets = GainAssets, sold_items = GainAcc},
                    SoldFireRole = role_trigger:fire(SoldEvt, NRole),
                    NewRole = SoldFireRole,
                    Text = util:fbin(?T("提现成功，~ts"), [Msg]),
                    notice:alert(NRole, Text),
                    push_shop(NRole),
                    log_one_click_draw_text(Logs, Role, NewRole),
                    role:send_buff_flush(),
                    {ok, NewRole};
                _ ->
                    role:send_buff_clean(),
                    false
            end;
        false -> false
    end;
one_click(Type = ?one_click_on_sale, Role = #role{id = Rid}) -> % 一键上架
    case ?CALL(?MODULE, {one_click, Rid, {Type}}) of
        {ok, false} -> {false, ?T("没有可以重新上架的物品")};
        {ok, RepeatCells} when is_list(RepeatCells) ->
            notice:alert(Role, ?T("重新上架成功")),
            push_shop(Role),
            log_one_click_sale_text(RepeatCells, Role),
            set_cell_timer(Role);
        _False ->
            ?ERR("一键上架错误:~w", [_False]),
            {false, ?T("没有可以重新上架的物品")}
    end;
one_click(_Type, _Role) -> ok.

%% @doc 提取收益事件
draw_assets_evts([], Evts) -> Evts;
draw_assets_evts([#gain{label = Label, val = Val} | Rest], Evts) ->
    draw_assets_evts(Rest, [{Label, Val} | Evts]);
draw_assets_evts([_ | Rest], Evts) ->
    draw_assets_evts(Rest, Evts).

%% 获取摊位信息
get_silver_shop(#role{id = Rid}) ->
    case ?lookup(?silver_tab, Rid) of
        [Shop = #market_silver_shop{}] -> {ok, Shop};
        [] -> false;
        false -> false
    end.

%% 获取商品（物品价格）
get_goods_price(ItemBaseId) ->
    ?get_goods_price(ItemBaseId).

%% 分页获取市场数据
get_pages(Start, End, Role) ->
    get_pages(?market_silver_types, Start, End, Role, []).

get_pages([], _Start, _End, _Role, Acc) ->
    Acc;
get_pages([Type | Rest], Start, End, Role, Acc) ->
    List = get_pages(Type, Start, End, Role),
    get_pages(Rest, Start, End, Role, [{Type, List} | Acc]).

get_pages(Type, Start, End, #role{m_market_silver = #m_market_silver{refresh = Refresh}}) when End > Start ->
    case lists:keyfind(Type, 1, Refresh) of
        {_, []} -> [];
        {_, List} -> List;
            %% case 1 =< Start andalso Start =< ?page_num andalso 1 < End andalso End =< ?page_num of
            %%     true ->
            %%         S = (Start - 1) * ?page_size,
            %%         Len = (End - Start + 1) * ?page_size,
            %%         ?INFO("分页数据[type:~w, start:~w, end:~w, len:~w]", [Type, Start, End, Len]),
            %%         case Len >= length(List) of
            %%             true ->
            %%                 List;
            %%             false ->
            %%                 lists:sublist(List, S + 1, Len)
            %%         end;
            %%     false ->
            %%         ?ERR("没有分页数据[type:~w, start:~w, end:~w]", [Type, Start, End]),
            %%         []
            %% end;
        false ->
            ?ERR("没有分页数据[type:~w, start:~w, end:~w]", [Type, Start, End]),
            []
    end;
get_pages(Type, Start, End, _Role) ->
    ?ERR("没有分页数据[type:~w, start:~w, end:~w]", [Type, Start, End]),
    [].

%% 开放摊位
open_cell(Role = #role{id = Rid}) ->
    case ?lookup(?silver_tab, Rid) of
        [#market_silver_shop{max_cell_id = MaxId}] ->
            case MaxId < ?max_cell_id of
                true ->
                    case market_silver_data:get_cell_loss(MaxId + 1) of
                        LossVal = [_ | _] ->
                            Loss = format:val_to_loss(LossVal, open_cell),
                            case role_gain:do_notice(Role, Loss) of
                                Rtn = {ok, LossRole = #role{id = Rid}} ->
                                    case ?CALL(?MODULE, {open_cell, Rid}) of
                                        ok ->
                                            push_shop(LossRole),
                                            LogText = log_open_cell_text(MaxId + 1, LossVal),
                                            log:save(market_silver, {LossRole, LogText}),
                                            log:log_gain(Loss, Role, LossRole, ?log_market_silver, util:fbin("摊位开放~w", [MaxId+1])),
                                            Rtn;
                                        false -> false
                                    end;
                                {false, #loss{label = silver_coin}} -> {false, ?T("银币不足")};
                                _ -> false
                            end;
                        _ -> false
                    end;
                _ ->
                    {false, util:fbin(?T("最多只可以开启~w个格子哟!"), [?max_cell_id])}
            end;
        _False -> {false, util:fbin(?T("最多只可以开启~w个格子哟!"), [?max_cell_id])}
    end.

%% @doc 查询市场价格（可以查到银币市场上所有的物品价格）
query_market_price(BaseId) ->
    case market_silver_data:get(BaseId) of
        Data = #market_silver_item_data{} ->
            case ?lookup(?price_tab, BaseId) of
                [#market_silver_price{price = Price}] ->
                    query_market_price(Price, Data);
                _False ->
                    ?ERR("未知银币市场物品[BaseId:~w]", [BaseId]),
                    false
            end;
        _ ->
            ?ERR("未知银币市场物品[BaseId:~w]", [BaseId]),
            false
    end.

query_market_price(Price, #market_silver_item_data{gain_label = Label, base_id = BaseId}) ->
    {Assets, Pcnt} =
        case Label of
            silver_coin -> {?assets_silver_coin, ?recover_pcnt};
            _ -> {?assets_gold, ?max_pcnt}
        end,
    NewPrice = util:ceil(Price * Pcnt),
    MarketPrice = #market_price{
        base_id = BaseId, price = NewPrice,
        assets = Assets, source = ?item_buy_source_market_silver
    },
    {ok, MarketPrice}.

%%--------------------------------------------------------------------
%% @doc
%% 刷新银币市场
%% <ol>
%% <li>判断是否是刷新类型：免费or消耗</li>
%% <li>若免费，直接刷新；否则扣除后，进行刷新</li>
%% <li>查找获取分类表，按每个种类进行刷新</li>
%% </ol>
%% @end
%%--------------------------------------------------------------------
refresh(?refresh, Role) ->
    Loss = [#loss{label = silver_coin, val = ?refresh_cost}],
    case role_gain:do_notice(Role, Loss) of
        {ok, LossRole = #role{m_market_silver = MMarketSilver}} ->
            TypeGoods = do_refresh(LossRole),
            Now = date:unixtime(),
            Time = Now + ?refresh_cool_down,
            NewRole = LossRole#role{m_market_silver = MMarketSilver#m_market_silver{refresh = TypeGoods, refresh_time = Time}},
            RtnList = get_pages(1, 2, NewRole),
            LogText = util:fbin(?LS("银币市场刷新，消耗金币300"), []),
            log:save(market_silver, {NewRole, LogText}),
            {ok, NewRole, {Time, RtnList}};
        _ ->
            notice:alert(?T("金币不足")),
            false
    end;
refresh(?free_refresh, Role = #role{m_market_silver = MMarketSilver = #m_market_silver{refresh = OldTypeGoods, refresh_time = RefreshTime}}) ->
    Now = date:unixtime(),
    case check_refresh_empty(OldTypeGoods) of
        true ->
            TypeGoods = do_refresh(Role),
            Time = Now + ?refresh_cool_down,
            NewRole = Role#role{m_market_silver = MMarketSilver#m_market_silver{refresh = TypeGoods, refresh_time = Time}},
            RtnList = get_pages(1, 2, NewRole),
            {ok, NewRole, {Time, RtnList}};
        _ ->
            case Now > RefreshTime - 3 of
                true ->
                    TypeGoods = do_refresh(Role),
                    Time = Now + ?refresh_cool_down,
                    NewRole = Role#role{m_market_silver = MMarketSilver#m_market_silver{refresh = TypeGoods, refresh_time = Time}},
                    RtnList = get_pages(1, 2, NewRole),
                    {ok, NewRole, {Time, RtnList}};
                false ->
                    false
            end
    end;
refresh(?get_refresh, Role = #role{m_market_silver = MMarketSilver = #m_market_silver{refresh = OldTypeGoods, refresh_time = RefreshTime}}) ->
    Now = date:unixtime(),
    case check_refresh_empty(OldTypeGoods) of
        true ->
            TypeGoods = do_refresh(Role),
            Time = Now + ?refresh_cool_down,
            NewRole = Role#role{m_market_silver = MMarketSilver#m_market_silver{refresh = TypeGoods, refresh_time = Time}},
            RtnList = get_pages(1, 2, NewRole),
            {ok, NewRole, {Time, RtnList}};
        _ ->
            RtnList = get_pages(1, 2, Role),
            {ok, {RefreshTime, RtnList}}
    end;
refresh(_Unknow, _Role) -> false.

%% @doc 刷新操作，第5次修改了。。。。
do_refresh(Role) ->
    TypeGoods = get_goods(?market_silver_types, Role, []),
    random_goods(TypeGoods, Role, []).

random_goods([], _Role, Acc) ->
    Acc;
random_goods([{Type, 0, List} | Rest], Role, Acc) ->
    random_goods(Rest, Role, [{Type, List} | Acc]);
random_goods([{Type, _Len, GoodsList} | Rest], Role, Acc) ->
    Size = ?show_count,
    Now = date:unixtime(),
    {Size1, RandAcc1, SPriceAcc} = rand_round_1(GoodsList, Size, Now, [], []),
    %% 统计每个现在已经刷新的商品数目 [{BaseId, Num}]
    StatusticsData = statistics_refresh_count(RandAcc1, []),
    MaxRfCount = calc_rfgoods_count(StatusticsData),
    {Size3, RandAcc3} = rand_round_3(Size1, Size1, SPriceAcc, Now, [], StatusticsData, MaxRfCount),
    NRandAcc = RandAcc3 ++ RandAcc1,

    SortRandAcc = sort_rand(NRandAcc, []),
    {DefRandAcc, NonDefRandAcc} = rand_round_4(Size3, SortRandAcc, []),
    NewRandAcc = shuffle_rand(NonDefRandAcc ++ DefRandAcc, 0, [], 0, []),
    SeqList = seq_goods(NewRandAcc, 1, Size, []),
    random_goods(Rest, Role, [{Type, SeqList} | Acc]).

%% @doc 第三轮，不足80个，则随机抽取玩家在售道具, 但是抽取的道具不能超过道具平均值的+5
rand_round_3(0, Size, _SPriceAcc, _Now, Acc, _StatusticsData, _MaxRfCount) -> {Size, Acc};
rand_round_3(Size, NSize, SPriceAcc, Now, Acc, StatusticsData, MaxRfCountVal) ->
    case util:rand_list(SPriceAcc) of
        SPrice = #market_silver_price{sellers = Sellers, item_base_id = BaseId} ->
            %% 非任务道具的刷新数量最多两个
            MaxRfCount = case is_quest_need(BaseId) of
                false -> ?max_not_quest_rf_count;
                true -> MaxRfCountVal
            end,
            Result = case lists:keyfind(BaseId, 1, StatusticsData) of
                {BaseId, Num} ->
                    {MaxRfCount > Num, Num};
                false -> {true, 0}
            end,
            case Result of
                {true, StNum} ->
                    RefreshList = check_rand_cell(Sellers, BaseId, Now, []),
                    case util:rand_list(RefreshList) of
                        Goods = #market_silver_refresh{seller_id = SellerId, cell_id = CellId} ->
                            NewSellers = lists:delete({SellerId, CellId}, Sellers),
                            NewSPrice = SPrice#market_silver_price{sellers = NewSellers},
                            NewSPriceAcc = lists:keystore(BaseId, #market_silver_price.item_base_id, SPriceAcc, NewSPrice),
                            %% 更新统计数据
                            NewStatusticsData = lists:keyreplace(BaseId, 1, StatusticsData, {BaseId, StNum + 1}),
                            rand_round_3(Size - 1, NSize - 1, NewSPriceAcc, Now, [Goods | Acc], NewStatusticsData, MaxRfCount );
                        _ ->
                            rand_round_3(Size - 1, NSize, SPriceAcc, Now, Acc, StatusticsData, MaxRfCount)
                    end;
                {false, _} ->
                    rand_round_3(Size - 1, NSize, SPriceAcc, Now, Acc,  StatusticsData, MaxRfCount)
            end;
        _ ->
            rand_round_3(Size - 1, NSize, SPriceAcc, Now, Acc,  StatusticsData, MaxRfCountVal)
    end.

%% @doc 排序
sort_rand([], Acc) ->
    lists:keysort(2, Acc);
sort_rand([Price = #market_silver_refresh{item_base_id = BaseId} | Rest], Acc) ->
    case lists:keyfind(BaseId, 1, Acc) of
        {_, Len, List} ->
            New = {BaseId, Len + 1, [Price | List]},
            NewAcc = lists:keystore(BaseId, 1, Acc, New),
            sort_rand(Rest, NewAcc);
        _ ->
            NewAcc = [{BaseId, 1, [Price]} | Acc],
            sort_rand(Rest, NewAcc)
    end.

shuffle_rand([], QLen, QAcc, OLen, OAcc) ->
    case QLen > OLen of
        true ->
            shuffle(OAcc) ++ shuffle(QAcc);
        false ->
            shuffle(QAcc) ++ shuffle(OAcc)
    end;
shuffle_rand([{_BaseId, Len, List} | Rest], QLen, QAcc, OLen, OAcc) ->
    shuffle_rand(Rest, QLen + Len, List ++ QAcc, OLen, OAcc).
% shuffle_rand([{BaseId, Len, List} | Rest], QLen, QAcc, OLen, OAcc) ->
%     case market_silver_data:get(BaseId) of
%         #market_silver_item_data{is_quest_need = ?true} ->
%             shuffle_rand(Rest, QLen + Len, List ++ QAcc, OLen, OAcc);
%         _ ->
%             shuffle_rand(Rest, QLen, QAcc, OLen + Len, List ++ OAcc)
%     end.



%% @doc 第四轮，如果还不足80，则系统补充较少的道具
rand_round_4(0, RandAcc, NonDefRandAcc) -> {RandAcc, NonDefRandAcc};
rand_round_4(_, [], NonDefRandAcc) -> {[], NonDefRandAcc};
rand_round_4(Size, RandAcc = [{BaseId, Len, List} | Rest], NonDefRandAcc) ->
    case ?lookup(?price_tab, BaseId) of
        [SPrice = #market_silver_price{}] ->
            case make_default_goods(BaseId, SPrice, Size, 1) of
                {Size, _} ->
                    rand_round_4(Size, Rest, [{BaseId, Len, List} | NonDefRandAcc]);
                {NSize, Default} ->
                    New = [{BaseId, Len + 1, Default ++ List} | Rest],
                    NewRandAcc = lists:keysort(2, New),
                    rand_round_4(NSize, NewRandAcc, NonDefRandAcc)
            end;
        _ ->
            rand_round_4(Size - 1, RandAcc, NonDefRandAcc)
    end.

%% @doc 第一、二轮抽取，抽取玩家在售道具，抽取10个道具，若道具种类不足10个，就随机重复，10个以上就每次刷出不一样的
rand_round_1(_, 0, _Now, Acc, SPriceAcc) ->
    {0, Acc, SPriceAcc};
rand_round_1([], Size, _Now, Acc, SPriceAcc) ->
    {Size, Acc, SPriceAcc};
rand_round_1([#market_silver_item_data{base_id = BaseId, is_quest_need = _IsQuestNeed} | Rest], Size, Now, Acc, SPriceAcc) ->
    case ?lookup(?price_tab, BaseId) of
        [SPrice = #market_silver_price{sellers = []}] ->
%%            RandNum = case IsQuestNeed of
%%                true -> ?rand_num;
%%                _ -> ?max_not_quest_rf_count
%%            end,
            RandNum = ?max_not_quest_rf_count,
            {NewSize, Default} = make_default_goods(BaseId, SPrice, Size, RandNum),
            rand_round_1(Rest, NewSize, Now, Default ++ Acc, SPriceAcc);
        [SPrice = #market_silver_price{sellers = Sellers, price = _Price}] ->
            RefreshList = check_rand_cell(Sellers, BaseId, Now, []),
%%            RandNum = case market_silver_data:get(BaseId) of
%%                    #market_silver_item_data{is_quest_need = ?false} -> ?max_not_quest_rf_count;
%%                    _ -> ?rand_num
%%                end,
            RandNum = ?max_not_quest_rf_count,
            case util:rand_list_n(RefreshList, RandNum) of
                RandList = [_ | _] ->
                    Len = length(RandList),
                    DelSellers = [{SellerId, CellId} ||
                                     #market_silver_refresh{seller_id = SellerId, cell_id = CellId} <- RandList],
                    NewSellers = sub_big_list(Sellers, DelSellers),
                    NewSPrice = SPrice#market_silver_price{sellers = NewSellers},
                    {NSize, Default} = case Len < 1 of
                       true ->
                           make_default_goods(BaseId, SPrice, Size, 1);
                       false -> {Size, []}
                    end,
                    NewSize = erlang:max(NSize - Len, 0),
                    NewAcc = Default ++ RandList ++ Acc,
                    rand_round_1(Rest, NewSize, Now, NewAcc, [NewSPrice | SPriceAcc]);
                _ ->
                    {NSize, Default} = make_default_goods(BaseId, SPrice, Size, 2),
                    rand_round_1(Rest, NSize, Now, Default ++ Acc, SPriceAcc)
            end;
        _ -> rand_round_1(Rest, Size, Now, Acc, SPriceAcc)
    end.

check_rand_cell([], _BaseId, _Now, Acc) -> Acc;
check_rand_cell([{Rid, CellId} | Rest], BaseId, Now, Acc) ->
    case ?lookup(?silver_tab, Rid) of
        [#market_silver_shop{cells = Cells}] ->
            case lists:keyfind(CellId, #market_silver_shop_cell.cell_id, Cells) of
                #market_silver_shop_cell{
                   status = Status, item_base_id = BaseId, num = Num, sale_time = SaleTime,
                   system_price = SysPrice, price = Price, item_attrs = Attrs, expiry = Expiry
                  } when Expiry > Now andalso Now > SaleTime
                      andalso (
                        Status =:= ?cell_status_none
                        orelse Status =:= ?cell_status_draw
                    ) ->
                    NewPrice = case SysPrice =:= 0 of
                                   true ->
                                       calc_system_price(Price);
                                   _ -> SysPrice
                               end,
                    Goods = #market_silver_refresh{
                        cell_id = CellId, item_base_id = BaseId, num = Num,
                        price = NewPrice, seller_id = Rid, item_attrs = Attrs
                    },
                    check_rand_cell(Rest, BaseId, Now, [Goods | Acc]);
                _False ->
                    check_rand_cell(Rest, BaseId, Now, Acc)
            end;
        _False ->
            check_rand_cell(Rest, BaseId, Now, Acc)
    end.

%% 编号
seq_goods([], _N, _Size, Acc) ->
    lists:reverse(Acc);
seq_goods(_Rest, N, Size, Acc) when N > Size ->
    lists:reverse(Acc);
seq_goods([Goods | Rest], N, Size, Acc) ->
    seq_goods(Rest, N + 1, Size, [Goods#market_silver_refresh{id = N} | Acc]).

%% @doc 生成系统默认商品
make_default_goods(BaseId, SPrice = #market_silver_price{price = BasePrice}, Size, MakeSize) ->
    DefaultPrice = util:ceil(BasePrice),
    SystemPrice = calc_system_price(DefaultPrice),
    case market_silver_data:get(BaseId) of
        Data = #market_silver_item_data{min_price = Min, max_price = Max, is_system = ?true, type = _Type, rand_num = {MinRand, MaxRand}, make_pcnt = MakePcent} ->
            case util:rand_per_mille(MakePcent) of
                true ->
                    NewPrice = erlang:min(erlang:max(Min, SystemPrice), Max),
                    RandNum = util:rand(MinRand, MaxRand),
                    List = lists:duplicate(MakeSize, RandNum),
                    PriceList = make_default_goods(List, BaseId, NewPrice, SPrice, Data, []),
                    NSize = erlang:max(Size - length(PriceList), 0),
                    {NSize, PriceList};
                _ ->
                    {Size, []}
            end;
        _ ->
            {Size, []}
    end.

make_default_goods([], _BaseId, _Price, _SPrice, _Data, Acc) -> Acc;
make_default_goods(
    [Num | Rest], BaseId, Price, SPrice,
    Data = #market_silver_item_data{},
    Acc
   ) ->
    Attrs = [],
    Refresh = #market_silver_refresh{
        item_base_id = BaseId, num = Num, price = Price, item_attrs = Attrs
    },
    make_default_goods(Rest, BaseId, Price, SPrice, Data, [Refresh | Acc]).

%% 获取商品集合配置
get_goods([], _Role, Acc) ->
    Acc;
get_goods([Type | Rest], Role, Acc) ->
    Goods = market_silver_data:get_item_by_type(Type),
    NewGoods = util:shuffle(Goods),
    {Len, FilterGoods} = filter_goods(NewGoods, Role, 0, []),
    get_goods(Rest, Role, [{Type, Len, FilterGoods} | Acc]).

%% 过滤刷新获得商品
filter_goods([], _Role, Count, Acc) ->
    {Count, lists:reverse(Acc)};
filter_goods([Goods | Rest], Role, Count, Acc) ->
    case check_goods([lev], Goods, Role) of
        true ->
            filter_goods(Rest, Role, Count + 1, [Goods | Acc]);
        false ->
            filter_goods(Rest, Role, Count, Acc)
    end.

%% 检查刷新的过滤条件
check_goods([], _Goods, _Role) ->
    true;
check_goods([lev | Rest], Data = #market_silver_item_data{open_lev = OpenLev}, Role = #role{lev = Lev}) when  OpenLev =< Lev ->
    check_goods(Rest, Data, Role);
check_goods(_Cond, _Data, _Role) ->
    false.

%% @doc 推送购买红点
push_ico_mark(Role) ->
    role:pack_send(Role, 23519, {}),
    ok.

%% @doc 检查摊位提现状态
check_cell_draw_status([]) ->
    false;

check_cell_draw_status([#market_silver_shop_cell{status = Status} | _Rest])
  when Status =:= ?cell_status_draw orelse Status =:= ?cell_status_sold orelse Status =:= ?cell_status_timeout ->
    true;
check_cell_draw_status([#market_silver_shop_cell{status = Status, expiry = Expiry} | Rest]) ->
    TimeOutStatus = ?check_cell_timeout_status(Status, date:unixtime()),
    case TimeOutStatus of
        ?cell_status_timeout -> true;
        _ -> check_cell_draw_status(Rest)
    end;
check_cell_draw_status(#role{id = Rid}) ->
    case ?lookup(?silver_tab, Rid) of
        [#market_silver_shop{cells = Cells}] ->
            check_cell_draw_status(Cells);
        _ ->
            false
    end;
check_cell_draw_status([_H | Rest]) ->
    check_cell_draw_status(Rest).

%% @doc 记录购买系统物品数量
record_recover_timeout(BaseId, Num) ->
    gen_server:cast(?MODULE, {record_recover_timeout, BaseId, Num}).

%% @doc 系统购买玩家超时的摊位物品
recover_timeout(Role = #role{id = Rid}) ->
    case ?lookup(?silver_tab, Rid) of
        [Shop = #market_silver_shop{}]->
            recover_timeout(Role, Shop);
        _ ->
            false
    end,
    remove.
recover_timeout(#role{id = Rid, pid = Pid}, #market_silver_shop{cells = Cells, pid = ShopPid}) ->
    Now = date:unixtime(),
    RecoverCells = recover_cell(Cells, Now, []),
    case RecoverCells of
        [] ->                                   % 没有超时回购的道具
            case ShopPid =:= Pid of
                true -> false;
                false ->
                    gen_server:cast(?MODULE, {login, Rid, Pid}),
                    false
            end;
        _ ->
            CellIds = [CellId || #market_silver_shop_cell{cell_id = CellId} <- RecoverCells],
            gen_server:cast(?MODULE, {recover_timeout, Rid, Pid, CellIds}),
            ok
    end.

%% @doc 设置摊位超时回收定时器
set_cell_timer(Role = #role{id = Rid}) ->
    case ?lookup(?silver_tab, Rid) of
        [#market_silver_shop{cells = []}] -> ok;
        [Shop] ->
            TimerRole = set_cell_timer(Role, Shop),
            {ok, TimerRole};
        _False -> ok
    end.
set_cell_timer(Role, #market_silver_shop{cells = []}) ->
    Role;
set_cell_timer(Role, #market_silver_shop{cells = Cells}) ->
    case get_cell_timer(Cells) of
        false ->
            Role;
        {ok, Timer} ->
            NewRole = role_timer:set(Timer, Role),
            NewRole
    end.

%% @doc 获得摊位定时器结构
get_cell_timer(Cells) ->
    Now = date:unixtime(),
    RecoverCells = recover_cell(Cells, Now, []),
    case RecoverCells of
        [] ->
            false;
        _ ->
            SortList = lists:keysort(#market_silver_shop_cell.expiry, RecoverCells),
            ValidList = [Cell || Cell = #market_silver_shop_cell{status = Status, expiry = Expiry} <- SortList,
                                 Status =/= ?cell_status_timeout, Expiry > Now],
            case ValidList of
                [#market_silver_shop_cell{expiry = Expiry} | _] ->
                    Timeout = erlang:max((Expiry - Now) * 1000, 1),
                    Timer = #timer{id = ?cell_timer, timeout = Timeout, m = ?MODULE, f = recover_timeout, a = []},
                    {ok, Timer};
                _ -> false
            end
    end.

recover_cell([], _Now, Acc) -> Acc;
recover_cell([Cell = #market_silver_shop_cell{status = Status, percent = Percent, item_base_id = BaseId} | Rest], Now, Acc)
    when (Status =:= ?cell_status_none orelse Status =:= ?cell_status_draw orelse Status =:= ?cell_status_timeout) ->
    {LimitPercent, _}  = market_silver_data:get_recover_upprice(BaseId),
    ?DEBUG("进行回购确认，道具:~w小于：~w进行回购",[BaseId, LimitPercent]),
    case Percent =< LimitPercent of
        true -> recover_cell(Rest, Now, [Cell | Acc]);
        false -> recover_cell(Rest, Now, Acc)
    end;
recover_cell([_ | Rest], Now, Acc) ->
    recover_cell(Rest, Now, Acc).

%% @doc 定时收购超时摊位物品
callback_recover_timeout(Role, Shop) ->
    push_ico_mark(Role),
    push_shop(Role, Shop),
    NewRole = set_cell_timer(Role, Shop),
    {ok, NewRole}.

%%%===================================================================
%%% gen_server callbacks
%%%===================================================================

init([]) ->
    ?INFO("[~w] 正在启动...", [?MODULE]),
    process_flag(trap_exit, true),
    case catch load_data() of
        ok ->
            TRef = reset_timer(),
            RecoverRef = set_server_recover_timer(),
            Pltm = case sys_env:get(platform) of undefined -> ""; TmpPltm -> TmpPltm end,
            ZoneId = case sys_env:get(zone_id) of undefined -> 0; TmpZoneId -> TmpZoneId end,
            ?INFO("[~w] 启动完成", [?MODULE]),
            {ok, #state{reset_timer = TRef, recover_timer = RecoverRef, platform = Pltm, zone_id = ZoneId}};
        Err ->
            ?ERR("[~w] 启动失败，无法载入数据[Err:~w]", [?MODULE, Err]),
            {stop, abnormal}
    end.

handle_call({on_sale, RoleId, Data}, _From, State) ->
    Reply = do_save_on_sale(RoleId, Data),
    {reply, Reply, State};
handle_call({buy, RoleId, Data}, _From, State) ->
    Reply = server_buy(RoleId, Data),
    {reply, Reply, State};
handle_call({open_cell, Rid}, _From, State) ->
    Reply = do_save_open_cell(Rid),
    {reply, Reply, State};
handle_call({one_click, Rid, Data}, _From, State) ->
    Reply = do_save_one_click(Rid, Data),
    {reply, Reply, State};
handle_call({take_off, Rid, Data}, _From, State) ->
    Reply = do_save_take_off(Rid, Data),
    {reply, Reply, State};
handle_call({draw, Rid, Data}, _From, State) ->
    Reply = do_save_draw(Rid, Data),
    {reply, Reply, State};
handle_call(server_recover, _From, State) ->
    Reply = server_recover(),
    {reply, Reply, State};
handle_call(_Request, _From, State) ->
    Reply = ok,
    {reply, Reply, State}.

handle_cast(reload, State) ->
    reload_data(),
    ?INFO("银币市场重载完成"),
    {noreply, State};
handle_cast({init_shop, Info}, State) ->
    server_init_shop(Info),
    {noreply, State};
handle_cast({revise_shop_cells, Rid}, State) ->
    server_revise_shop_cells(Rid),
    {noreply, State};
handle_cast({record_recover_timeout, BaseId, Num}, State) ->
    server_record_recover_timeout(BaseId, Num, timeout),
    {noreply, State};
handle_cast({recover_timeout, Rid, Pid, CellIds}, State) ->
    server_recover_timeout(Rid, Pid, CellIds),
    {noreply, State};
handle_cast({auto_buy_seller, ItemInfo}, State) ->
    case catch package:merge(ItemInfo) of
        NewInfo = [_ | _] ->
            server_auto_buy_seller(NewInfo);
        _ -> skip
    end,
    {noreply, State};
handle_cast({login, Rid, Pid}, State) ->
    case ?lookup(?silver_tab, Rid) of
        [Shop = #market_silver_shop{}] ->
            save(?silver_tab, Shop#market_silver_shop{pid = Pid});
        _ -> false
    end,
    {noreply, State};
handle_cast({logout, Rid}, State) ->
    server_logout(Rid),
    {noreply, State};
handle_cast(Msg, State) ->
    ?ERR("[~w]接收到错误的消息[~w]", [?MODULE, Msg]),
    {noreply, State}.

handle_info(reset, #state{reset_timer = TRef} = State) ->
    erlang:cancel_timer(TRef),
    reset_price(State),
    NewTRef = reset_timer(),
    garbage_collect(),
    ?INFO("0点重置银币市场服务器价格完成"),
    {noreply, State#state{reset_timer = NewTRef}};
handle_info(server_recover, #state{recover_timer = TRef} = State) ->
    erlang:cancel_timer(TRef),
    server_recover(),
    garbage_collect(),
    ?DEBUG("定时10分钟回收玩家道具"),
    NewTRef = set_server_recover_timer(),
    {noreply, State#state{recover_timer = NewTRef}};
handle_info(_Info, State) ->
    {noreply, State}.

terminate(Reason, State) ->
    clean(State),
    case Reason of
        normal -> ?INFO("银币市场正常关闭:[~w]", [?MODULE]);
        shutdown -> ?INFO("由Supervisor主动shutdown银币市场进程");
        _Unknow -> ?ERR("银币市场关闭异常:[Reason:~w]", [_Unknow])
    end,
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%%%===================================================================
%%% Internal functions
%%%===================================================================

push_take_off(Role, Data) ->
    role:pack_send(Role, 23506, Data).

push_draw(Role, Data) ->
    role:pack_send(Role, 23511, Data).

push_shop(Role) ->
    case get_silver_shop(Role) of
        false -> false;
        {ok, Shop} -> role:pack_send(Role, 23507, {Shop})
    end,
    ok.
push_shop(Role, Shop) ->
    role:pack_send(Role, 23507, {Shop}),
    ok.

%% @doc 重载银币市场数据
load_data() ->
    %% 载入银币市场摊位信息表
    ?silver_tab = ets:new(?silver_tab, [set, named_table, ?authorize, {keypos, #market_silver_shop.rid}]),
    {ok, ?silver_tab} = dets:open_file(?silver_tab, [{file, ?silver_tab_path}, {keypos, #market_silver_shop.rid}, {type, set}]),
    ?silver_tab = dets:to_ets(?silver_tab, ?silver_tab),

    %% 载入银币市场物品信息表
    ?price_tab = ets:new(?price_tab, [set, named_table, ?authorize, {keypos, #market_silver_price.item_base_id}]),
    {ok, ?price_tab} = dets:open_file(?price_tab, [{file, ?price_tab_path}, {keypos, #market_silver_price.item_base_id}, {type, set}]),
    silver_shop_var(),
    silver_price_ver(),
    reload_data(),
    ok.

%% @doc 价格数据版本转换
silver_price_ver() ->
    FunPrice = fun(SilverPrice, Acc) ->
                       case market_ver:silver_price_ver(SilverPrice) of
                           {ok, NVerPrice = #market_silver_price{sellers = Sellers}} ->
                               NewSellers = remove_duplicate(Sellers),
                               NewSilverPrice = NVerPrice#market_silver_price{sellers = NewSellers},
                               [NewSilverPrice | Acc];
                           {false, _Msg} -> [SilverPrice | Acc]
                       end
               end,
    case dets:foldl(FunPrice, [], ?price_tab) of
        {error, PriceErr} ->
            ?ERR("银币市场价格数据载入错误:~w", [PriceErr]),
            false;
        PriceList ->
            ok = dets:insert(?price_tab, PriceList),
            true = ets:insert(?price_tab, PriceList),
            ok
    end.

%% @doc 摊位数据版本转换
silver_shop_var() ->
    FunShop = fun(Shop, Acc) ->
                       case market_ver:silver_shop_ver(Shop) of
                           {ok, NShop = #market_silver_shop{}} ->
                               [NShop | Acc];
                           {false, _Msg} -> [Shop | Acc]
                       end
               end,
    case dets:foldl(FunShop, [], ?silver_tab) of
        {error, ShopErr} ->
            ?ERR("银币市场摊位数据载入错误:~w", [ShopErr]),
            false;
        ShopList ->
            ok = dets:insert(?silver_tab, ShopList),
            true = ets:insert(?silver_tab, ShopList),
            ok
    end.

%% 更新市场物品信息表
reload_data() ->
    Now = date:unixtime(),
    {Date, _Time} = date:seconds_to_datetime(Now),
    CfgItems = market_silver_data:get_all_items(),
    ItemList = ets:tab2list(?price_tab),
    {AddItems, DelItems} = reload_data(ItemList, CfgItems, Date, [], [], []),
    [delete(?price_tab, Id) || Id <- DelItems],
    save(?price_tab, AddItems),
    garbage_collect(),
    ok.

%% 配置表和ets的商品作比较
reload_data([], CfgItems, _Date, UpdateItems, DelItems, PriceChain) ->
    AddItems =
        [#market_silver_price{item_base_id = ItemBaseId, price = Price} ||
            #market_silver_item_data{base_id = ItemBaseId, def_price = Price} <- CfgItems
        ],
    NewUpdateItems = AddItems ++ UpdateItems,
    NewItems = reload_price(PriceChain, NewUpdateItems, CfgItems),
    {NewItems, DelItems};
reload_data(
    [PriceRec = #market_silver_price{item_base_id = ItemBaseId, sellers = Sellers, price = _Price} | Rest],
    CfgItems, Date, UpdateItems, DelItems, PriceChain
   ) ->
    case lists:keyfind(ItemBaseId, #market_silver_item_data.base_id, CfgItems) of
        Data = #market_silver_item_data{update_time = Date, def_price = DefPrice, group = Group} ->
            UpdatePriceRec = PriceRec#market_silver_price{price = DefPrice, deal_price = []},
            NewPriceRec = fix_price(UpdatePriceRec),
            NewPriceChain = case Group > 0 of
                                true ->
                                    case lists:keyfind(Group, 1, PriceChain) of
                                        {_, List} ->
                                            NewList = [Data | List],
                                            DelPriceChan = lists:keydelete(Group, 1, PriceChain),
                                            [{Group, NewList} | DelPriceChan];
                                        _ -> [{Group, [Data]} | PriceChain]
                                    end;
                                _ -> PriceChain
                            end,
            NewCfgItems = lists:keydelete(ItemBaseId, #market_silver_item_data.base_id, CfgItems),
            reload_data(Rest, NewCfgItems, Date, [NewPriceRec | UpdateItems], DelItems, NewPriceChain);
        #market_silver_item_data{} ->
            NewCfgItems = lists:keydelete(ItemBaseId, #market_silver_item_data.base_id, CfgItems),
            NewPriceRec = fix_price(PriceRec),
            reload_data(Rest, NewCfgItems, Date, [NewPriceRec | UpdateItems], DelItems, PriceChain);
        false ->
            reload_cells(Sellers),
            reload_data(Rest, CfgItems, Date, UpdateItems, [ItemBaseId | DelItems], PriceChain)
    end.

%% @doc 重载价格
reload_price([], Update, _Cfg) -> Update;
reload_price([{_, List} | Rest], Update, Cfg) ->
    SortList = lists:keysort(#market_silver_item_data.group_id, List),
    NewUpdate = do_reload_price(SortList, Update, Cfg),
    reload_price(Rest, NewUpdate, Cfg).

do_reload_price([], Update, _Cfg) -> Update;
do_reload_price([#market_silver_item_data{pre_base_id = 0} | Rest], Update, Cfg) -> % 链首
    do_reload_price(Rest, Update, Cfg);
do_reload_price([Data = #market_silver_item_data{base_id = BaseId} | Rest], Update, Cfg) ->
    NewUpdate =
        case calc_chain_price(Data, Update, Cfg) of
            {ok, NewPriceRec} ->
                lists:keystore(BaseId, #market_silver_price.item_base_id, Update, NewPriceRec);
            _ -> Update
        end,
    do_reload_price(Rest, NewUpdate, Cfg).

%% @doc 0点重置时，重新计算链式物品的价格
recalc_chain_price([], _Date, _WorldLev, _State, Acc) -> Acc;
recalc_chain_price([{_, PriceList, DataList} | Rest], Date, WorldLev, State, Acc) ->
    SortList = lists:keysort(#market_silver_item_data.group_id, DataList),
    NewPriceList = do_recalc_chain_price(SortList, Date, WorldLev, State, PriceList, DataList),
    recalc_chain_price(Rest, Date, WorldLev, State, NewPriceList ++ Acc).

do_recalc_chain_price([], _Date, _WorldLev, _State, Update, _Cfg) -> Update;
do_recalc_chain_price([Data = #market_silver_item_data{pre_base_id = 0, base_id = BaseId} | Rest], Date, WorldLev, State, Update, Cfg) -> % 链首
    NewUpdate =
        case lists:keyfind(BaseId, #market_silver_price.item_base_id, Update) of
            PriceRec = #market_silver_price{} ->
                NewPrice = calc_base_price(PriceRec, Data, WorldLev, State, Date),
                %% ?DEBUG("BaseId:~w, NewPrice:~w", [BaseId, NewPrice]),
                NewPriceRec = PriceRec#market_silver_price{price = NewPrice, deal_price = []},
                lists:keystore(BaseId, #market_silver_price.item_base_id, Update, NewPriceRec);
            _ -> Update
        end,
    do_recalc_chain_price(Rest, Date, WorldLev, State, NewUpdate, Cfg);
do_recalc_chain_price([Data = #market_silver_item_data{base_id = BaseId} | Rest], Date, WorldLev, State, Update, Cfg) ->
    NewUpdate =
        case calc_chain_price(Data, Update, Cfg) of
            {ok, NPriceRec} ->
                NewPrice = calc_base_price(NPriceRec, Data, WorldLev, State, Date),
                %% ?DEBUG("BaseId:~w, ChainPrice:~w, NewPrice:~w", [BaseId, NPriceRec#market_silver_price.price, NewPrice]),
                NewPriceRec = NPriceRec#market_silver_price{price = NewPrice, deal_price = []},
                lists:keystore(BaseId, #market_silver_price.item_base_id, Update, NewPriceRec);
            _ -> Update
        end,
    do_recalc_chain_price(Rest, Date, WorldLev, State, NewUpdate, Cfg).

%% @doc 链式价格计算
calc_chain_price(
    Data = #market_silver_item_data{
        pre_base_id = PreBaseId, pre_pcnt = PrePcnt,
        base_id = BaseId, chain_type = ChainType
    },
    Update, Cfg
   ) ->
    case lists:keyfind(BaseId, #market_silver_price.item_base_id, Update) of
        PriceRec = #market_silver_price{} ->
            case get_item_pre_price(PreBaseId, Update, Cfg) of
                {ok, PrePrice} ->
                    NewPriceRec =
                        case ChainType of
                            ?market_silver_price_mutil_pre ->
                                calc_price_mutil_pre(Data, PriceRec, PrePrice, PrePcnt);
                            _ ->
                                calc_price_ge_pre(Data, PriceRec, PrePrice, PrePcnt)
                        end,
                    {ok, NewPriceRec};
                _ -> false
            end;
        _ -> false
    end.

%% @doc 获取前置物品的价格
get_item_pre_price(PreBaseId, Update, Cfg) ->
    case lists:keyfind(PreBaseId, #market_silver_price.item_base_id, Update) of
        #market_silver_price{price = TmpPrePrice} ->
            {ok, TmpPrePrice};
        _ ->
            case ?lookup(?price_tab, PreBaseId) of
                [#market_silver_price{price = TmpPrePrice}] -> {ok, TmpPrePrice};
                _ ->
                    case lists:keyfind(PreBaseId, #market_silver_item_data.base_id, Cfg) of
                        #market_silver_item_data{def_price = TmpPrePrice} ->
                            {ok, TmpPrePrice};
                        _ -> false
                    end
            end
    end.

%% @doc 计算不低于前置价格的联动价格
calc_price_ge_pre(#market_silver_item_data{min_price = MinPrice, def_price = DefPrice, max_price = MaxPrice, base_id = _BaseId}, PriceRec = #market_silver_price{price = CurPrice}, PrePrice, Pcnt) ->
    CalcPrice = util:floor(PrePrice * Pcnt / 1000),
    CompPrice1 = erlang:max(MinPrice, DefPrice),
    CompPrice2 = erlang:max(CompPrice1, CurPrice),
    CompPrice3 = erlang:max(CompPrice2, CalcPrice),
    Price = erlang:min(CompPrice3, MaxPrice),
    ?DEBUG("银币市场重新计算联动价格（不低于前置），BaseId:~w, PrePrice:~w, CurPrice:~w, CalcPrice:~w, Pcnt:~w, Price:~w",
           [_BaseId, PrePrice, CurPrice, CalcPrice, Pcnt, Price]),
    PriceRec#market_silver_price{price = Price}.

%% @doc 计算前置价格倍数的联动价格
calc_price_mutil_pre(#market_silver_item_data{base_id = _BaseId}, PriceRec, PrePrice, Pcnt) ->
    Price = util:floor(PrePrice * Pcnt / 1000),
    ?DEBUG("银币市场重新计算联动价格（前置倍数），BaseId:~w, PrePrice:~w, Pcnt:~w, Price:~w",
           [_BaseId, PrePrice, Pcnt, Price]),
    PriceRec#market_silver_price{price = Price}.

%% @doc 重载摊位
reload_cells([]) -> ok;
reload_cells([{Rid, CellId} | Rest]) ->
    case ?lookup(?silver_tab, Rid) of
        [Shop = #market_silver_shop{cells = Cells}] ->
            case lists:keytake(CellId, #market_silver_shop_cell.cell_id, Cells) of
                {value, Cell, RestCells} ->
                    NewCell = Cell#market_silver_shop_cell{status = ?cell_status_abandon},
                    NewCells = [NewCell | RestCells],
                    save(?silver_tab, Shop#market_silver_shop{cells = NewCells}),
                    reload_cells(Rest);
                false ->
                    reload_cells(Rest)
            end;
        _ ->
            reload_cells(Rest)
    end.

%% 重置服务器物品基础价格
reset_price(State) ->
    Now = date:unixtime(),
    {Date, _Time} = date:seconds_to_datetime(Now),
    PriceList = ets:tab2list(?price_tab),
    WorldLev = 0, %% world_lev:get_world_lev(),
    NewList = reset_price(PriceList, Date, WorldLev, State, [], []),
    ResetList = [SilverPrice#market_silver_price{day_auto = 0, day_recover = 0} || SilverPrice <- NewList],
    save(?price_tab, ResetList),
    ok.

%% 重置非链式物品价格数据
reset_normal_price(SilverPrice = #market_silver_price{item_base_id = ItemBaseId}, WorldLev, State, Date) ->
    case market_silver_data:get(ItemBaseId) of
        Data = #market_silver_item_data{group = Group} when Group > 0 ->
            {chain, Data};
        Data = #market_silver_item_data{} ->
            NewPrice = calc_base_price(SilverPrice, Data, WorldLev, State, Date),
            NSilverPrice = SilverPrice#market_silver_price{price = NewPrice, deal_price = []},
            {normal, NSilverPrice};
        _False -> false
    end.

%% 重置价格数据
reset_price([], Date, WorldLev, State, NormalAcc, ChainAcc) ->
    NewChainPrice = recalc_chain_price(ChainAcc, Date, WorldLev, State, []),
    NewChainPrice ++ NormalAcc;
reset_price([Price | Rest], Date, WorldLev, State, NormalAcc, ChainAcc) ->
    case reset_normal_price(Price, WorldLev, State, Date) of
        {normal, NewPrice} ->
            NewNormalAcc = [NewPrice | NormalAcc],
            reset_price(Rest, Date, WorldLev, State, NewNormalAcc, ChainAcc);
        {chain, Data = #market_silver_item_data{group = Group}} ->
            NewChainAcc =
                case lists:keyfind(Group, 1, ChainAcc) of
                    {_, PriceList, List} ->
                        NewList = [Data | List],
                        NewPriceList = [Price | PriceList],
                        DelChainAcc = lists:keydelete(Group, 1, ChainAcc),
                        [{Group, NewPriceList, NewList} | DelChainAcc];
                    _ -> [{Group, [Price], [Data]} | ChainAcc]
                end,
            reset_price(Rest, Date, WorldLev, State, NormalAcc, NewChainAcc);
        _ ->
            reset_price(Rest, Date, WorldLev, State, NormalAcc, ChainAcc)
    end.

%% @doc 计算基础价格
calc_base_price(
    #market_silver_price{price = Price, deal_price = DealList, day_recover = _DayRecover, day_auto = _DayAuto, item_base_id = BaseId},
    #market_silver_item_data{
        min_price = MinPrice, max_price = MaxPrice, base_id = BaseId,
        update_time = UpdateTime, def_price = DefPrice, open_lev = WorldLevCfg
    },
    WorldLev,
    #state{},
    Date
   ) ->
    {RtnPrice, _RtnNum, _RtnAvgPrice} =
    case UpdateTime =:= Date of
        true -> {DefPrice, 0, 0};
        false ->
            Flag = WorldLev >= WorldLevCfg,
            Num = length(DealList),
            %% ?DEBUG("计算基础价格Flag:~w, Id:~w, num:~w, world_lev:~w", [Flag, _ItemBaseId, Num, {WorldLev, NextTime}]),
            if
                Num < 10 andalso Flag -> % 开放，并且成交量小于10
                    %% 前一天成交量低于10个（包括玩家向系统购买的），则下降2%的价格（如果当前价格 < 初始价格*90%，则这一条不再生效）
                    Tag1 = util:floor(DefPrice * 0.9),
                    NewPrice = case Tag1 > Price of
                                   true -> Price;
                                   false -> util:floor(Price * 0.98)
                               end,
                    {NewPrice, Num, 0};
                Num >= 10 andalso Flag -> % 开放，并且成交量大于等于10
                    %% ============== 旧公式 =================
                    %% 明日价格=（今日成交平均价 - 今日价格）/ 2 + 今日价格
                    %% AvgPrice = avg_price(DealList, 0, 0),
                    %% BasePrice = erlang:round((AvgPrice - Price) / 2 + Price),

                    %% ============== 新公式 =================
                    AvgPrice = list_avg(DealList),
                    {_, LimitUpPrice} = market_silver_data:get_recover_upprice(BaseId),
                    Tag1 = util:floor(Price * LimitUpPrice / 100),
                    BasePrice =
                        if
                            %% 当 平均价 > 服务器价 * 105%： 价格 = 服务器价 +（平均价 - 服务器价 * 105%）* 0.25
                            AvgPrice > Tag1 ->
                                Price + (AvgPrice - Tag1) * 0.25;
                            %% 当 平均价 < 服务器价： 价格 = 服务器价格 - （服务器价格 - 平均价格）* 0.5
                            AvgPrice < Price ->
                                Price - (Price - AvgPrice) * 0.5;
                            %% 当 服务器价 =< 平均价 =< 服务器价 * 105%： 价格 = 服务器价格 * 98%
                            true ->
                                Price * 0.98
                        end,
                    NewPrice = erlang:min(MaxPrice, erlang:max(MinPrice, util:floor(BasePrice))),
                    {NewPrice, Num, AvgPrice};
                true -> {Price, Num, 0}
            end
    end,
    %% 物品$$默认起始价格$$前一天起始价格$$今日起始价格$$平均价$$成交量$$当日回购数量$$当日快捷购买数量
%%    ItemStr = item:attr(name, BaseId),
%%    Title = "0点更新",
%%    Msg = util:flist("~ts$$~w$$~w$$~w$$~w$$~w$$~w$$~w",
%%                     [ItemStr, DefPrice, Price, RtnPrice, RtnAvgPrice, RtnNum, DayRecover, DayAuto]),
    %% log:market_silver_server(?log_market_silver_server, Pltm, ZoneId, Title, Msg),
    Price.

%% @doc 更新下架物品数据
do_save_take_off(Rid, {CellId}) ->
    case ?lookup(?silver_tab, Rid) of
        [Shop = #market_silver_shop{cells = Cells, free_ids = FreeIds}] ->
            case lists:keytake(CellId, #market_silver_shop_cell.cell_id, Cells) of
                {value, #market_silver_shop_cell{status = ?cell_status_sold}, _RestCells} ->
                    {false, ?cell_status_sold};
                {value, #market_silver_shop_cell{status = Status, item_base_id = ItemBaseId, num = Num}, RestCells}
                    when Status =:= ?cell_status_none orelse Status =:= ?cell_status_timeout orelse Status =:= ?cell_status_abandon ->
                    ?DEBUG("物品下架, Rid:~w, 位置ID:~w, 物品Id:~w, 数量:~w", [Rid, CellId, ItemBaseId, Num]),
                    NewShop = Shop#market_silver_shop{cells = RestCells, free_ids = [CellId | FreeIds]},
                    case ?lookup(?price_tab, ItemBaseId) of
                        [PriceRec = #market_silver_price{sellers = Sellers}] ->
                            NewSellers = lists:delete({Rid, CellId}, Sellers),
                            save(?price_tab, PriceRec#market_silver_price{sellers = NewSellers}),
                            save(?silver_tab, NewShop),
                            {ok, {ItemBaseId, Num}};
                        _ when Status =:= ?cell_status_abandon ->
                            save(?silver_tab, NewShop),
                            {ok, {ItemBaseId, Num}};
                        _ ->
                            false
                    end;
                false ->
                    false
            end;
        _ ->
            false
    end.

%% @doc 更新收益提取数据
do_save_draw(Rid, {CellId}) ->
    case ?lookup(?silver_tab, Rid) of
        [Shop = #market_silver_shop{cells = Cells, free_ids = FreeIds}] ->
            case lists:keytake(CellId, #market_silver_shop_cell.cell_id, Cells) of
                {value, _Cell = #market_silver_shop_cell{price = Price, num = 0, sold_num = SoldNum, item_base_id = BaseId, percent = Percent}, RestCells} ->
                    NewShop = Shop#market_silver_shop{free_ids = [CellId | FreeIds], cells = RestCells},
                    save(?silver_tab, NewShop),
                    DrawItem = #market_silver_draw_item{base_id = BaseId, num = SoldNum, pcnt = Percent, price = Price},
                    {ok, DrawItem};
                {value, Cell = #market_silver_shop_cell{price = Price, sold_num = SoldNum, expiry = Expiry, item_base_id = BaseId, percent = Percent}, RestCells} ->
                    Now = date:unixtime(),
                    NewStatus = ?check_cell_timeout_status(?cell_status_none),
                    NewCell = Cell#market_silver_shop_cell{sold_num = 0, status = NewStatus},
                    NewShop = Shop#market_silver_shop{cells = [NewCell | RestCells]},
                    save(?silver_tab, NewShop),
                    DrawItem = #market_silver_draw_item{base_id = BaseId, num = SoldNum, pcnt = Percent, price = Price},
                    {ok, DrawItem};
                _False -> false
            end;
        _ -> false
    end.

%% @doc 保存开放格子
do_save_open_cell(Rid) ->
    case ?lookup(?silver_tab, Rid) of
        [Shop = #market_silver_shop{free_ids = FreeIds, max_cell_id = MaxId}] ->
            case MaxId < ?max_cell_id of
                true ->
                    NewMaxId = MaxId + 1,
                    NewShop = Shop#market_silver_shop{free_ids = [NewMaxId | FreeIds], max_cell_id = NewMaxId},
                    save(?silver_tab, NewShop),
                    ok;
                _ ->
                    false
            end;
         _ ->
            false
    end.

%% @doc 购买后，保存卖家摊位数据
server_buy(_Rid, {CellId, SellerId, PurchsNum}) ->
    case ?lookup(?silver_tab, SellerId) of
        [Shop = #market_silver_shop{cells = Cells, pid = SellerPid}] ->
            case lists:keytake(CellId, #market_silver_shop_cell.cell_id, Cells) of
                {value, Cell = #market_silver_shop_cell{status = Status, num = Num, sold_num = SouldNum}, RestCells}
                    when Num >= PurchsNum andalso
                         (Status =:= ?cell_status_none orelse Status =:= ?cell_status_draw) ->
                    RestNum = Num - PurchsNum,
                    NewSoldNum = SouldNum + PurchsNum,
                    NewStatus = case RestNum =:= 0 of
                                    true -> ?cell_status_sold;
                                    false -> ?cell_status_draw
                                end,
                    NewCell = Cell#market_silver_shop_cell{status = NewStatus, num = RestNum, sold_num = NewSoldNum},
                    NewShop = Shop#market_silver_shop{cells = [NewCell | RestCells]},
                    case save(?silver_tab, NewShop) of
                        true ->
                            server_buy_price(NewCell, SellerId, SellerPid);
                        false ->
                            false
                    end;
                _ ->
                    false
            end;
        _ ->
            false
    end.

%% @doc 购买后，保存购买物品价格数据
server_buy_price(#market_silver_shop_cell{cell_id = CellId, item_base_id = ItemBaseId, status = Status, price = Price, num = Num}, SellerId, Pid) ->
    case ?lookup(?price_tab, ItemBaseId) of
        [PriceRec = #market_silver_price{deal_price = Deal, sellers = Sellers}] ->
            NewSellers = case Status of
                             ?cell_status_sold ->
                                 lists:delete({SellerId, CellId}, Sellers);
                             ?cell_status_draw ->
                                 Sellers
                         end,
            case save(?price_tab, PriceRec#market_silver_price{deal_price = [Price | Deal], sellers = NewSellers}) of
                true ->
                    case is_pid(Pid) of
                        true ->
                            role:apply(async, Pid, {?MODULE, push_ico_mark, []});
                        false -> ok
                    end,
                    {ok, Num};
                false -> false
            end;
        _ -> false
    end.

do_save_on_sale(RoleId, {CellId, Price, Num, Percent}) ->     % 重新上架
    case ?lookup(?silver_tab, RoleId) of
        [Shop = #market_silver_shop{cells = Cells}] ->
            case lists:keytake(CellId, #market_silver_shop_cell.cell_id, Cells) of
                {value, Cell = #market_silver_shop_cell{item_base_id = ItemBaseId}, RestCells} ->
                    Now = date:unixtime(),
                    Expiry = Now + ?expired_time,
                    SaleTime = calc_sale_time(Now),
                    SystemPrice = calc_system_price(ItemBaseId, Price),
                    NewCell = Cell#market_silver_shop_cell{
                        price = Price, status = ?cell_status_none, num = Num,
                        sold_num = 0, expiry = Expiry, percent = Percent, sale_time = SaleTime,
                        system_price = SystemPrice
                    },
                    NewShop = Shop#market_silver_shop{cells = [NewCell | RestCells]},
                    case ?lookup(?price_tab, ItemBaseId) of
                        [PriceRec = #market_silver_price{sellers = Sellers}] ->
                            DelSellers = lists:delete({RoleId, CellId}, Sellers),
                            NewSellers = [{RoleId, CellId} | DelSellers],
                            MaxStepPrice = update_max_step(PriceRec, NewCell),
                            NewPriceRec = MaxStepPrice#market_silver_price{sellers = NewSellers},
                            save(?silver_tab, NewShop),
                            save(?price_tab, NewPriceRec),
                            ok;
                        _ ->
                            false
                    end;
                false ->
                    false
            end;
        _Err ->
            false
    end;
do_save_on_sale(RoleId, {BaseId, Num, Price, Percent, CellId, Attrs}) -> %% 上架
    case ?lookup(?silver_tab, RoleId) of
        [Shop = #market_silver_shop{free_ids = FreeIds, cells = Cells}] ->
            RestFreeIds = lists:delete(CellId, FreeIds),
            Now = date:unixtime(),
            Expiry = Now + ?expired_time,
            SaleTime = calc_sale_time(Now),
            SystemPrice = calc_system_price(BaseId, Price),
            NewCell = #market_silver_shop_cell{
                cell_id = CellId, item_base_id = BaseId, num = Num, sale_time = SaleTime,
                price = Price, expiry = Expiry, item_attrs = Attrs, percent = Percent,
                system_price = SystemPrice
            },
            NewShop = Shop#market_silver_shop{free_ids = RestFreeIds, cells = [NewCell | Cells]},
            case ?lookup(?price_tab, BaseId) of
                [PriceRec = #market_silver_price{sellers = Sellers}] ->
                    NewSellers = [{RoleId, CellId} | Sellers],
                    MaxStepPrice = update_max_step(PriceRec, NewCell),
                    NewPriceRec = MaxStepPrice#market_silver_price{sellers = NewSellers},
                    save(?silver_tab, NewShop),
                    save(?price_tab, NewPriceRec),
                    ok;
                _ ->
                    ?DEBUG("查询物品[~w]价格报错", [BaseId]),
                    false
            end;
        _Err ->
            ?DEBUG("查询摊位[~w]信息报错, ~w", [RoleId, _Err]),
            false
    end.

do_save_one_click(Rid, {?one_click_on_sale}) -> % 一键上架
    case ?lookup(?silver_tab, Rid) of
        [Shop = #market_silver_shop{cells = Cells}] ->
            Now = date:unixtime(),
            {PriceRecList, NewCells, RepeatCells} = one_click_on_sale(Cells, Rid, Now, [], [], []),
            NewShop = Shop#market_silver_shop{cells = NewCells},
            case PriceRecList of
                [_ | _] ->
                    save(?silver_tab, NewShop),
                    save(?price_tab, PriceRecList),
                    {ok, RepeatCells};
                _ ->
                    save(?silver_tab, NewShop),
                    {ok, false}
            end;
        _Err ->
            false
    end;
do_save_one_click(Rid, {?one_click_draw}) ->    % 一键提现
    case ?lookup(?silver_tab, Rid) of
        [Shop = #market_silver_shop{cells = Cells, free_ids = FreeIds}] ->
            Now = date:unixtime(),
            {NewCells, NewFreeIds, GainAcc} = one_click_draw(Cells, Now, Rid, FreeIds, [], []),
            NewShop = Shop#market_silver_shop{cells = NewCells, free_ids = NewFreeIds},
            save(?silver_tab, NewShop),
            {ok, GainAcc};
        _ -> false
    end.

one_click_on_sale([], _Rid, _Now, PriceRecList, Cells, RepeatCells) ->
    {PriceRecList, Cells, RepeatCells};
one_click_on_sale(
    [Cell = #market_silver_shop_cell{status = Status, expiry = Expiry, item_base_id = ItemBaseId, cell_id = CellId}
     | Rest],
    Rid, Now, PriceRecList, Cells, RepeatCells
   )  when Status =:= ?cell_status_timeout
           orelse (Status =:= ?cell_status_none andalso Now >= Expiry) ->
    case ?lookup(?price_tab, ItemBaseId) of
        [PriceRec = #market_silver_price{sellers = Sellers, price = Price}] ->
            NewCell = Cell#market_silver_shop_cell{expiry = Now + ?expired_time, price = Price, status = ?cell_status_none},
            MaxStepPrice = update_max_step(PriceRec, NewCell),
            NewPriceRec = MaxStepPrice#market_silver_price{sellers = [{Rid, CellId} | lists:delete({Rid, CellId}, Sellers)]},
            one_click_on_sale(Rest, Rid, Now, [NewPriceRec | PriceRecList], [NewCell | Cells], [NewCell | RepeatCells]);
        _ ->
            %% ?DEBUG("查询物品[~w]价格报错", [ItemBaseId]),
            one_click_on_sale(Rest, Rid, Now, PriceRecList, [Cell | Cells], RepeatCells)
    end;
one_click_on_sale([Cell | Rest], Rid, Now, PriceRecList, Cells, RepeatCells) ->
    one_click_on_sale(Rest, Rid, Now, PriceRecList, [Cell | Cells], RepeatCells).

one_click_draw([], _Now, _Rid, FreeIds, Cells, Acc) -> {Cells, FreeIds, Acc};
one_click_draw(
    [Cell = #market_silver_shop_cell{
         sold_num = SoldNum, num = Num, cell_id = CellId, price = Price,
         expiry = Expiry, item_base_id = BaseId, percent = Pcnt,
         item_attrs = ItemAttrs} | Rest
    ], Now, Rid, FreeIds, Cells, Acc
   ) when SoldNum > 0 ->
    {NewFreeIds, NewCells} =
        case Num =:= 0 of
            true ->
                case ?lookup(?price_tab, BaseId) of
                    [Price = #market_silver_price{sellers = Sellers}] ->
                        NewSellers = lists:delete({Rid, CellId}, Sellers),
                        NewPrice = Price#market_silver_price{sellers = NewSellers},
                        save(?price_tab, NewPrice),
                        ok;
                    _ -> ok
                end,
                {[CellId | FreeIds], Cells};
            false ->
                NewStatus = ?check_cell_timeout_status(?cell_status_none),
                NewCell = Cell#market_silver_shop_cell{sold_num = 0, status = NewStatus},
                {FreeIds, [NewCell | Cells]}
        end,
    DrawItem = #market_silver_draw_item{
        base_id = BaseId, num = SoldNum, price = Price, pcnt = Pcnt,
        attrs = ItemAttrs, cell_id = CellId, rest = Num
    },
    NewAcc = [DrawItem | Acc],
    one_click_draw(Rest, Now, Rid, NewFreeIds, NewCells, NewAcc);
one_click_draw([Cell | Rest], Now, Rid, FreeIds, Cells, Acc) ->
    one_click_draw(Rest, Now, Rid, FreeIds, [Cell | Cells], Acc).

%% @doc 保存购买系统商品数量
-spec server_recover_timeout(BaseId, Num, Source) -> true | false when
        BaseId :: pos_integer(), Num :: pos_integer(),
        Source :: auto | timeout.
server_record_recover_timeout(BaseId, Num, Source) ->
    case ?lookup(?price_tab, BaseId) of
        [SilverPrice = #market_silver_price{recover_num = CurNum, day_auto = DayAuto}] ->
            NSilverPrice =
                case CurNum < ?silver_max_recover of
                    true ->
                        Max = erlang:min(CurNum + Num, ?silver_max_recover),
                        SilverPrice#market_silver_price{recover_num = Max};
                    false -> SilverPrice
                end,
            NDayAuto = case Source of auto -> DayAuto + Num; _ -> DayAuto end,
            NewPrice = NSilverPrice#market_silver_price{day_auto = NDayAuto},
            save(?price_tab, NewPrice);
        _False -> false
    end.

%% @doc 系统自动玩家超时摊位的物品
server_recover_timeout(Rid, Pid, CellIds) ->
    case ?lookup(?silver_tab, Rid) of
        [Shop = #market_silver_shop{cells = Cells, pid = ShopPid}] ->
            IsPush = ?false,
            case do_server_recover_timeout(CellIds, Cells, Rid, IsPush) of
                {?false, _} ->
                    case ShopPid =:= Pid of
                        true -> false;
                        false -> save(?silver_tab, Shop#market_silver_shop{pid = Pid})
                    end;
                {?true, NewCells} ->
                    NewShop = Shop#market_silver_shop{cells = NewCells, pid = Pid},
                    role:apply(async, Pid, {?MODULE, callback_recover_timeout, [NewShop]}),
                    save(?silver_tab, NewShop)
            end;
        _False -> false
    end.

do_server_recover_timeout([], Cells, _Rid, IsPush) ->
    {IsPush, Cells};
do_server_recover_timeout([CellId | Rest], Cells, Rid, IsPush) ->
    case server_recover_cell(CellId, Cells, Rid) of
        {ok, _, RecoverPrice, NewCell} ->
            AvgPrice = update_avg_step(RecoverPrice, NewCell),
            save(?price_tab, AvgPrice),
            NewCells = lists:keystore(CellId, #market_silver_shop_cell.cell_id, Cells, NewCell),
            do_server_recover_timeout(Rest, NewCells, Rid, ?true);
        false ->
            do_server_recover_timeout(Rest, Cells, Rid, IsPush)
    end.

%% @doc 更新道具平均品阶
update_avg_step(
    SPrice = #market_silver_price{item_base_id = ItemBaseId, ext = Ext},
    #market_silver_shop_cell{item_attrs = Attrs}
   ) ->
    case market_silver_data:get(ItemBaseId) of
        #market_silver_item_data{type = _Type, step = Step}
            when Step > 0 ->
            case lists:keyfind(?market_silver_item_step, 1, Attrs) of
                {_, CellStep} ->
                    {ok, AvgStep} = get_silver_price_ext(avg_step, SPrice, Step),
                    NewAvgStep = (AvgStep + CellStep) div 2,
                    NewExt = lists:keystore(avg_step, 1, Ext, {avg_step, NewAvgStep}),
                    SPrice#market_silver_price{ext = NewExt};
                _ -> SPrice
            end;
        _ -> SPrice
    end.

%% @doc 更新道具的最高品质
update_max_step(
    SPrice = #market_silver_price{item_base_id = _ItemBaseId, ext = _Ext},
    #market_silver_shop_cell{item_attrs = _Attrs}) ->
    SPrice.
%%    case market_silver_data:get(ItemBaseId) of
%%        #market_silver_item_data{type = Type, step = Step}
%%            when Step > 0 ->
%%            case lists:keyfind(?market_silver_item_step, 1, Attrs) of
%%                {_, CellStep} ->
%%                    {ok, MaxStep} = get_silver_price_ext(max_step, SPrice, Step),
%%                    case CellStep > MaxStep of
%%                        true ->
%%                            NewExt = lists:keystore(max_step, 1, Ext, {max_step, CellStep}),
%%                            SPrice#market_silver_price{ext = NewExt};
%%                        false -> SPrice
%%                    end;
%%                _ -> SPrice
%%            end;
%%        _ -> SPrice
%%    end.

server_recover_cell(CellId, Cells, Rid) ->
    case lists:keyfind(CellId, #market_silver_shop_cell.cell_id, Cells) of
        Cell = #market_silver_shop_cell{status = ?cell_status_timeout} ->
            do_server_recover_cell(Rid, Cell);
        Cell = #market_silver_shop_cell{status = Status}
          when Status =:= ?cell_status_none orelse Status =:= ?cell_status_draw ->
            do_server_recover_cell(Rid, Cell);
        _False -> false
    end.

do_server_recover_cell(
    SellerId,
    Cell = #market_silver_shop_cell{item_base_id = BaseId, num = Num, sold_num = SoldNum, cell_id = CellId}
   ) ->
    LimitNum = erlang:min(Num, 5),
    case ?lookup(?price_tab, BaseId) of
        [#market_silver_price{recover_num = 0}] ->
            false;
        [Price = #market_silver_price{recover_num = RequireNum, day_recover = DayRecover, sellers = Sellers}]
            when LimitNum =< RequireNum ->
            NDayRecover = DayRecover + LimitNum,
            NRequireNum = RequireNum - LimitNum,
            UpdatePrice = Price#market_silver_price{recover_num = NRequireNum, day_recover = NDayRecover},
            {NewPrice, NewCell} =
                case Num > LimitNum of
                    true ->
                        NewSoldNum = SoldNum + LimitNum,
                        NewNum = Num - LimitNum,
                        UpdateCell =  Cell#market_silver_shop_cell{
                            status = ?cell_status_draw, sold_num = NewSoldNum, num = NewNum
                        },
                        {UpdatePrice, UpdateCell};
                    false ->
                        NewSoldNum = SoldNum + LimitNum,
                        UpdateCell = Cell#market_silver_shop_cell{
                            status = ?cell_status_sold, sold_num = NewSoldNum, num = 0
                        },
                        NewSellers = lists:delete({SellerId, CellId}, Sellers),
                        RtnPrice = UpdatePrice#market_silver_price{sellers = NewSellers},
                        {RtnPrice, UpdateCell}
                end,
            {ok, LimitNum, NewPrice, NewCell};
        [Price = #market_silver_price{recover_num = RequireNum, day_recover = DayRecover}] ->
            NewSoldNum = SoldNum + RequireNum,
            NewNum = Num - RequireNum,
            NDayRecover = DayRecover + RequireNum,
            UpdatePrice = Price#market_silver_price{recover_num = 0, day_recover = NDayRecover},
            UpdateCell = Cell#market_silver_shop_cell{status = ?cell_status_draw, sold_num = NewSoldNum, num = NewNum},
            {ok, RequireNum, UpdatePrice, UpdateCell};
        _False -> false
    end.

%% @doc 定时器，12点更新市场数据
reset_timer() ->
    Now = date:unixtime(),
    Time = date:unixtime({next_day, Now}),
    erlang:send_after((Time - Now) * 1000, self(), reset).

%% @doc 服务器定时回收玩家超时摊位道具
set_server_recover_timer() ->
    NextDiff = 10 * 60,
    erlang:send_after(NextDiff * 1000, self(), server_recover).

%% @doc 退出前清理
clean(#state{reset_timer = TRef}) ->
    erlang:cancel_timer(TRef),
    ?DEBUG("清理银币市场数据"),
    util:close_dets(?silver_tab),
    util:close_dets(?price_tab).

%% 洗牌，乱序
shuffle(L) ->
    List1 = [{rand:uniform(), X} || X <- L],
    List2 = lists:keysort(1, List1),
    [E || {_, E} <- List2].

%% @doc 获取摊位
get_cell(CellId, #role{id = Rid}) ->
    case ?lookup(?silver_tab, Rid) of
        [#market_silver_shop{cells = Cells}] ->
            case lists:keyfind(CellId, #market_silver_shop_cell.cell_id, Cells) of
                Cell = #market_silver_shop_cell{} ->
                    {ok, Cell};
                false -> false
            end;
        _False -> false
    end.

%% @doc 定时回收玩家超时摊位道具
server_recover() ->
    Now = date:unixtime(),
    F = fun(#market_silver_price{sellers = Sellers = [_ | _], recover_num = Num}, Acc) when Num > 0 ->
                merge_sellers(Sellers, Acc);
           (_H, Acc) -> Acc
        end,
    Rids = ets:foldl(F, [], ?price_tab),
    Shops = recover_shops(Rids, Now, []),
    ShuffleShops = shuffle(Shops),
    do_server_recover(ShuffleShops, Now, []).

%% @doc 合并相同的卖家
merge_sellers([], Acc) -> Acc;
merge_sellers([{Rid, _} | Rest], Acc) ->
    NewAcc =
        case lists:member(Rid, Acc) of
            true -> Acc;
            _ -> [Rid | Acc]
        end,
    merge_sellers(Rest, NewAcc).

%% @doc 需要进行回收的摊位
recover_shops([], _Now, Shops) -> Shops;
recover_shops([Rid | Rest], Now, Shops) ->
    case ?lookup(?silver_tab, Rid) of
        [Shop = #market_silver_shop{pid = Pid}] when is_pid(Pid) ->
            recover_shops(Rest, Now, [Shop | Shops]);
        [Shop = #market_silver_shop{last_logout = LastLogout}] when Now - LastLogout < 86400 -> % 小于1天
            recover_shops(Rest, Now, [Shop | Shops]);
        _ -> recover_shops(Rest, Now, Shops)
    end.

do_server_recover([], _Now, ShopList) ->
    [role:apply(async, Pid, {?MODULE, push_ico_mark, []}) || #market_silver_shop{pid = Pid} <- ShopList, is_pid(Pid)],
    save(?silver_tab, ShopList),
    {ok, ShopList};
do_server_recover([Shop = #market_silver_shop{cells = Cells, rid = Rid} | Rest], Now, ShopList) ->
    RecoverCells = recover_cell(Cells, Now, []),
    CellIds = [CellId || #market_silver_shop_cell{cell_id = CellId} <- RecoverCells],
    case do_server_recover_timeout(CellIds, Cells, Rid, ?false) of
        {?false, _} ->
            do_server_recover(Rest, Now, ShopList);
        {?true, NewCells} ->
            NewShop = Shop#market_silver_shop{cells = NewCells},
            do_server_recover(Rest, Now, [NewShop | ShopList])
    end.

%% @doc 服务器自动购买(role_gain)
server_auto_buy_seller([]) ->
    ok;
server_auto_buy_seller([{BaseId, Num} | Rest]) ->
    case ?lookup(?price_tab, BaseId) of
        [#market_silver_price{sellers = []}] ->
            server_record_recover_timeout(BaseId, Num, auto),
            server_auto_buy_seller(Rest);
        [#market_silver_price{sellers = Sellers}] ->
            server_auto_buy_seller(Num, Sellers, BaseId),
            server_auto_buy_seller(Rest);
        _ ->
            server_auto_buy_seller(Rest)
    end;
server_auto_buy_seller([_ | Rest]) ->
    server_auto_buy_seller(Rest);
server_auto_buy_seller(_) ->
    false.

server_auto_buy_seller(0, _Sellers, _BaseId) ->
    ok;
server_auto_buy_seller(Num, [], BaseId) ->
    server_record_recover_timeout(BaseId, Num, auto),
    ok;
server_auto_buy_seller(Num, [{SellerId, CellId} | Rest], BaseId) ->
    case ?lookup(?silver_tab, SellerId) of      % @todo 合并同一个卖家的同一种物品
        [Shop = #market_silver_shop{cells = Cells}] ->
            case server_recover_cell(CellId, Cells, SellerId) of
                {ok, RecoverNum, SilverPrice = #market_silver_price{day_auto = DayAuto}, NewCell} ->
                    NewCells = lists:keystore(CellId, #market_silver_shop_cell.cell_id, Cells, NewCell),
                    NewNum = erlang:max(Num - RecoverNum, 0),
                    NewDayAuto = DayAuto + RecoverNum,
                    NSilverPrice = SilverPrice#market_silver_price{day_auto = NewDayAuto},
                    save(?price_tab, NSilverPrice),
                    save(?silver_tab, Shop#market_silver_shop{cells = NewCells}),
                    server_auto_buy_seller(NewNum, Rest, BaseId);
                _False ->
                    server_auto_buy_seller(Num, Rest, BaseId)
            end;
        _False ->
            server_auto_buy_seller(Num, Rest, BaseId)
    end.

%% @doc 计算上架时间
calc_sale_time(Now) ->
    Rand = util:rand(5, 10),
    Now + Rand * 60.

%% @doc 计算价格随机波动±5%后的出售价格
calc_system_price(Price) ->
    Rand = util:rand(1, 10),
    case Rand >= 5 of
        true ->
            %% Percent = (Rand rem 5) / 100,
            Percent = (5 + Rand - 10) / 100,
            util:ceil(Price * Percent) + Price;
        false ->
            Percent = (5 - Rand) / 100,
            Price - util:ceil(Price * Percent)
    end.
calc_system_price(ItemBaseId, Price) ->
    SystemPrice = calc_system_price(Price),
    case market_silver_data:get(ItemBaseId) of
        #market_silver_item_data{min_price = Min, max_price = Max} ->
            erlang:min(Max, erlang:max(Min, SystemPrice));
        _ -> SystemPrice
    end.

%% @doc 修复因回购bug产生的脏数据
fix_price(SPrice = #market_silver_price{item_base_id = BaseId, sellers = Sellers}) ->
    NewSellers = del_dirty_sellers(Sellers, BaseId, []),
    SPrice#market_silver_price{sellers = NewSellers}.

del_dirty_sellers([], _BaseId, Sellers) -> Sellers;
del_dirty_sellers([{Rid, CellId} | Rest], BaseId, Sellers) ->
    NewSellers =
        case ?lookup(?silver_tab, Rid) of
            [#market_silver_shop{cells = Cells}] ->
                case lists:keyfind(CellId, #market_silver_shop_cell.cell_id, Cells) of
                    #market_silver_shop_cell{item_base_id = BaseId} ->
                        [{Rid, CellId} | Sellers];
                    _False ->
                        Sellers
                end;
            _ -> Sellers
        end,
    del_dirty_sellers(Rest, BaseId, NewSellers).

%% @doc 获得价格信息的额外数据
get_silver_price_ext(Tag, #market_silver_price{ext = Ext}, Default) ->
    case lists:keyfind(Tag, 1, Ext) of
        {Tag, Val} -> {ok, Val};
        _ -> {ok, Default}
    end.

%% @doc 列表去重
remove_duplicate([]) -> [];
remove_duplicate(L = [_|_]) -> sets:to_list(sets:from_list(L)).

%% @doc 购买日志
%% 消耗(loss)$$获得(gain)$$卖家ID(id)$$卖家平台(platform)$$平台ID(zone_id)$$卖家名称(name)$$摊位编号(cell_id)$$手续费(tax)$$摊位物品(cell)

log_purchs_text(default, _Loss, {BaseId, Num}) ->
    ItemStr = item:attr(name, BaseId),
    util:fbin(?LS("银币市场购买系统生成的~w个~ts"),[Num, ItemStr]);
log_purchs_text({_RId, Name, CellId}, _Loss, {BaseId, Num}) ->
    ItemStr = item:attr(name, BaseId),
    util:fbin(?LS("银币市场购买~ts摊位~w，购买~w个~ts"),[Name, CellId, Num, ItemStr]);
log_purchs_text(_Unknow, Loss, Items) ->
    ?ERR("未知购买日志:[~w][~w][~w]", [_Unknow, Loss, Items]),
    "".

%% @doc 上架日志格式
log_on_sale_text(#item{base_id = ItemBaseId}, Num, Price, CellId) ->
    ItemStr = item:attr(name, ItemBaseId),
    util:fbin(?LS("银币市场上架~w个~w ~ts,价格~w,摊位~w"),[Num, ItemBaseId, ItemStr, Price, CellId]);
log_on_sale_text(_Unknow, Num, Price, CellId) ->
    ?ERR("未知日志:[~w][~w][~w][~w]", [_Unknow, Num, Price, CellId]),
    "".

%% @doc 重新上架日志格式
log_on_sale_again_text(#market_silver_shop_cell{cell_id = CellId, item_base_id = ItemBaseId, num = OldNum}, NewNum, PrePrice) ->
    ItemStr = item:attr(name, ItemBaseId),
    util:fbin(?LS("银币市场重新上架~w个~w ~ts,原剩数量：~w,价格~w,摊位~w"),[NewNum, ItemBaseId, ItemStr, OldNum, PrePrice, CellId]).


%% @doc 一键重新上架
log_one_click_sale_text([], _Role) -> ok;
log_one_click_sale_text(
    [#market_silver_shop_cell{
        cell_id = CellId, item_base_id = ItemBaseId, num = Num,
        price = Price
     } | Rest], Role
   ) ->
    CellStr = util:flist("{~w,~ts,~w,~w}", [ItemBaseId, item:attr(name, ItemBaseId), Num, Price]),
    LogText = util:fbin(?LS("一键重新上架,CellId:~w,CellStr:~ts"), [CellId, CellStr]),
    log:save(market_silver, {Role, LogText}),
    log_one_click_sale_text(Rest, Role).

%% @doc 提现日志
log_draw_text(#market_silver_shop_cell{cell_id = CellId, item_base_id = ItemBaseId, sold_num = SoldNum, num = Num, price = Price}, ExtraCoin, GainCoin) ->
    item:attr(name, ItemBaseId),
    CellStr = util:flist("{~w, ~w,~ts,~w,~w}", [CellId, ItemBaseId, item:attr(name, ItemBaseId), Num, Price]),
    util:fbin(?LS("银币市场提现卖出~w 提现~w 手续费~w，摊位数据:~ts"),[SoldNum, GainCoin, ExtraCoin, CellStr]).

%% @doc 一键提现
log_one_click_draw_text([], _Role, _NewRole) -> ok;
log_one_click_draw_text([H | Rest], Role, NewRole) ->
    case H of
        #{
             base_id := BaseId, label := _Label, price := Price,
             num := Num, fee := AddFee, gain_val := GainVal,
             cell_id := CellId, rest := RestNum
         } ->
            item:attr(name, BaseId),
            CellStr = util:flist("{~w, ~w,~ts,~w,~w}", [CellId, BaseId, item:attr(name, BaseId), RestNum, Price]),
            LogText = util:fbin(?LS("银币市场提现卖出~w 提现~w 手续费~w，摊位数据:~ts"),[Num, GainVal, AddFee, CellStr]),
            log:save(market_silver, {NewRole, LogText}),
            ok;
        _ -> ok
    end,
    log_one_click_draw_text(Rest, Role, NewRole).

%% @doc 下架日志
log_take_off_text(#market_silver_shop_cell{cell_id = CellId}, {ItemBaseId, Num}) ->
    ItemStr = item:attr(name, ItemBaseId),
    util:fbin(?LS("银币市场下架~w个~w ~ts,摊位~w"),[Num, ItemBaseId, ItemStr, CellId]).

%% @doc 开放摊位
log_open_cell_text(CellId, LossVal) ->
    util:fbin(?LS("开放摊位,CellId:~w,消耗:~w"), [CellId, LossVal]).

%% 计算玩家某类商品的最大刷新数目, 总页码数 / 刷新总类数 + 2
calc_rfgoods_count( StatisticeInfo) ->
    TypeCount = calc_type_count(StatisticeInfo),
    TotalCount = ?show_count,
    Count = case TypeCount =:= 0 of
        true -> TypeCount + 1;
        false -> TypeCount
    end,
    TotalCount div Count + 2.

calc_type_count(StatisticeInfo) ->
    calc_type_count(StatisticeInfo, 0).

calc_type_count([], Num) -> Num;
calc_type_count([{BaseId, _N} | Rest], Num) ->
    case is_quest_need(BaseId) of
        true -> calc_type_count(Rest, Num + 1);
        false -> calc_type_count(Rest, Num)
    end.

is_quest_need(BaseId) ->
    case market_silver_data:get(BaseId) of
        #market_silver_item_data{is_quest_need = ?true} -> true;
        _ -> false
    end.

statistics_refresh_count([], RetAcc) -> RetAcc;
statistics_refresh_count([#market_silver_refresh{item_base_id = BaseId} | Rest], RetAcc) ->
    case lists:keyfind(BaseId, 1, RetAcc) of
        {BaseId, OldNum} ->
            NewAcc = lists:keyreplace(BaseId, 1, RetAcc, {BaseId, OldNum + 1}),
            statistics_refresh_count(Rest, NewAcc);
        false ->
            statistics_refresh_count(Rest, [ {BaseId, 1} | RetAcc])
    end.

check_refresh_empty([]) ->
    true;
check_refresh_empty([ {_, Goods} | Rest]) ->
    case Goods of
        [_ | _] ->
            false;
        [] ->
            check_refresh_empty(Rest);
        _ ->
            false
    end;
check_refresh_empty(_) ->
    false.


%% 对大列表进行'--'操作
sub_big_list(L1, L2) ->
    H1 = ordsets:from_list(L1),
    H2 = ordsets:from_list(L2),
    ordsets:subtract(H1, H2).

%% 整数列表平均值
list_avg(List) ->
    list_avg(List, 0, 0).
list_avg([], _Sum, 0) ->
    0;
list_avg([], Sum, Len) ->
    erlang:round(Sum / Len);
list_avg([Int | Rest], Sum, Len) when is_integer(Int) ->
    list_avg(Rest, Sum + Int, Len + 1);
list_avg([_H | Rest], Sum, Len) ->
    list_avg(Rest, Sum, Len).
