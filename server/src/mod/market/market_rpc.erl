%%%-------------------------------------------------------------------
%%% @author liwl <liwl@syg.com>
%%% @copyright (C) 2015, liwl
%%% @doc
%%%   仙市（金、铜钱仙市）相关RPC操作
%%% @end
%%% Created : 11 Mar 2015 by liwl <liwl@syg.com>
%%%-------------------------------------------------------------------
-module(market_rpc).

%% Headers
-include("common.hrl").
-include("role.hrl").
-include("gain.hrl").
-include("notice.hrl").
-include("market_gold.hrl").

%% APIs
-export([handle/3]).

%%%===================================================================
%%% APIs
%%%===================================================================

%%%% 获取金币仙市指定分类数据
%%handle(23500, {Catalg}, Role) ->
%%    case market_gold:get_items_by_catalg(Catalg, Role) of
%%        {ok, Data} -> {reply, Data};
%%        _ -> ok
%%    end;
%%
%%%% 购买金币仙市物品 (单次超过20个不给购买)
%%handle(23501, {_BaseId, Num}, _Role) when Num > 20 ->
%%    ok;
%%handle(23501, {BaseId, Num}, Role) ->
%%    role:send_buff_begin(),
%%    case market_gold:buy(Role, BaseId, Num) of
%%        {ok, NewRole} ->
%%            role:send_buff_flush(),
%%            {reply, {?true}, NewRole};
%%        {false, Reason} ->
%%            role:send_buff_clean(),
%%            notice:alert(Role, Reason),
%%            {reply, {?false}};
%%        false ->
%%            role:send_buff_clean(),
%%            ok
%%    end;
%%
%%%% 出售物品到金币仙市
%%handle(23502, {Id, Num}, Role) ->
%%    case market_gold:sold(Role, Id, Num) of
%%        Rtn = {ok, NewRole} ->
%%            {reply, {?true}, NewRole};
%%        false ->
%%            {reply, {?false}}
%%    end;
%%
%%
%%%% 推送变更物品数据
%%handle(23518, Catalg, Role) ->
%%    market_gold:push_change_items(Role, Catalg),
%%    ok;
%%
%%%%%===================================================================
%%%%% 铜钱仙市
%%%%%===================================================================
%%
%%%% 摆摊上架
%%handle(23504, {Type, ItemId, Num, Percent, CellId}, Role) ->
%%    role:send_buff_begin(),
%%    case market_silver:on_sale(Type, {ItemId, Num, Percent, CellId}, Role) of
%%        Rtn = {reply, _Reply, _NRole} ->
%%            role:send_buff_flush(),
%%            Rtn;
%%        Rtn = {ok, _NRole} ->
%%            role:send_buff_flush(),
%%            notice:alert(?T("上架成功")),
%%            Rtn;
%%        {false, Msg} ->
%%            role:send_buff_clean(),
%%            notice:alert(Msg),
%%            ok;
%%        _False ->
%%            role:send_buff_clean(),
%%            ok
%%    end;
%%
%%%% 购买铜钱仙市物品
%%handle(23505, {Type, RefreshId, 0}, Role) ->
%%    handle(23505, {Type, RefreshId, 1}, Role);
%%handle(23505, {Type, RefreshId, PurchsNum}, Role) ->
%%    role:send_buff_begin(),
%%    case market_silver:buy_n(Type, RefreshId, PurchsNum, Role) of
%%        Rtn = {ok, #role{}} ->
%%            role:send_buff_flush(),
%%            Rtn;
%%        Rtn = {reply, _Reply, #role{}} ->
%%            role:send_buff_flush(),
%%            Rtn;
%%        {reply, Reply, Msg, NRole = #role{}} ->
%%            role:send_buff_flush(),
%%            notice:alert(NRole, Msg),
%%            {reply, Reply, NRole};
%%        {reply, Reply, Msg} ->
%%            role:send_buff_clean(),
%%            notice:alert(Role, Msg),
%%            {reply, Reply};
%%        {false, Msg} ->
%%            role:send_buff_clean(),
%%            notice:alert(Role, Msg),
%%            ok;
%%        _False ->
%%            role:send_buff_clean(),
%%            ok
%%    end;
%%
%%%% 摆摊下架
%%handle(23506, {CellId}, Role) ->
%%    role:send_buff_begin(),
%%    case market_silver:take_off(CellId, Role) of
%%        Rtn = {ok, #role{}} ->
%%            role:send_buff_flush(),
%%            Rtn;
%%        {false, Int} when is_integer(Int) ->
%%            role:send_buff_clean(),
%%            market_silver:push_shop(Role),
%%            ok;
%%        {false, Msg} ->
%%            role:send_buff_clean(),
%%            notice:alert(Role, Msg),
%%            ok;
%%        _ ->
%%            role:send_buff_clean(),
%%            ok
%%    end;
%%
%%%% 获取铜钱摊位数据
%%handle(23507, {}, Role) ->
%%    case market_silver:get_silver_shop(Role) of
%%        {ok, Shop} ->
%%            {reply, {Shop}};
%%        false ->
%%            ok
%%    end;
%%
%%%% 获取铜钱物品价格
%%handle(23508, {BaseId}, _Role) ->
%%    case market_silver:get_goods_price(BaseId) of
%%        {ok, Price} ->
%%            {reply, {BaseId, Price}};
%%        false ->
%%            ok
%%    end;
%%
%%%% 刷新铜钱仙市数据
%%handle(23509, {Type}, Role) ->
%%    case market_silver:refresh(Type, Role) of
%%        {ok, NRole, Rtn} ->
%%            {reply, Rtn, NRole};
%%        {ok, Rtn = {_, _}} ->
%%            {reply, Rtn};
%%        _ ->
%%            ok
%%    end;
%%
%%%% 分页获取铜钱仙市数据
%%handle(23510, {Type, Start, End}, Role) ->
%%    case market_silver:get_pages(Type, Start, End, Role) of
%%        List when is_list(List) ->
%%            {reply, {Type, List}};
%%        {false, Msg} ->
%%            notice:alert(Msg),
%%            ok;
%%        _False ->
%%            ok
%%    end;
%%
%%%% 提取铜钱仙市摊位收益
%%handle(23511, {CellId}, Role) ->
%%    case market_silver:draw(CellId, Role) of
%%        Rtn = {ok, #role{}} ->
%%            Rtn;
%%        {false, Msg} ->
%%            notice:alert(Msg),
%%            ok;
%%        _ ->
%%            ok
%%    end;
%%
%%%% 开放新摊位
%%handle(23512, {}, Role) ->
%%    role:send_buff_begin(),
%%    case market_silver:open_cell(Role) of
%%        {ok, NRole} ->
%%            role:send_buff_flush(),
%%            {ok, NRole};
%%        {false, Msg} ->
%%            role:send_buff_clean(),
%%            notice:alert(Msg),
%%            ok;
%%        _ ->
%%            role:send_buff_clean(),
%%            ok
%%    end;
%%
%%%% 重新上架
%%handle(23513, {CellId, Percent, Num}, Role) ->
%%    role:send_buff_begin(),
%%    case market_silver:on_sale_again(CellId, Percent, Num, Role) of
%%        Rtn = {ok, _NRole} ->
%%            role:send_buff_flush(),
%%            Rtn;
%%        {false, Msg} ->
%%            role:send_buff_clean(),
%%            notice:alert(Role, Msg),
%%            ok;
%%        _ ->
%%            role:send_buff_clean(),
%%            ok
%%    end;
%%
%%%% 一键操作
%%handle(23514, {Type}, Role) ->
%%    case market_silver:one_click(Type, Role) of
%%        Rtn = {ok, _NRole} ->
%%            Rtn;
%%        {false, Msg} ->
%%            notice:alert(Msg),
%%            ok;
%%        _False ->
%%            ok
%%    end;
%%
%%%% 获取仙市多个物品价格
%%handle(23516, {TupleList}, Role) ->
%%    case market:query_all_price(TupleList, Role) of
%%        {ok, Acc} ->
%%            {reply, {Acc}};
%%        false ->
%%            ok
%%    end;
%%
%%
%%%% @doc 请求当前已购买数据
%%handle(23520, {}, Role) ->
%%    market_gold:push_23520(Role),
%%    ok;
%%
%%%% @doc 请求铜钱仙市是否有可提现摊位
%%handle(23519, {}, Role) ->
%%    case market_silver:check_cell_draw_status(Role) of
%%        true ->
%%            {reply, {}};
%%        false ->
%%            ok
%%    end;


%% 容错处理
handle(_Code, _Args, _) ->
    ?DEBUG("接收到错误的请求:[Code:~w][Args:~w]", [_Code, _Args]),
    ok.
