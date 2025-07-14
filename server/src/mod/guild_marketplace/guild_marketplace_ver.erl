%%----------------------------------------------------
%% 公会宝库数据转换
%%
%% @author linguohui
%%----------------------------------------------------
-module(guild_marketplace_ver).
-export([
    do/1
]).
-include("common.hrl").
-include("role.hrl").
-include("guild_marketplace.hrl").

%%公会宝库数据转换
do(Data = #guild_marketplace{ver = ?guild_marketplace_ver, item_list = ItemList, board_list = BoardList}) ->
    NewItemList = [do_item(Item) || Item <- ItemList],
    NewBoardList = [do_board(Board) || Board <- BoardList],
    NewData = Data#guild_marketplace{item_list = NewItemList, board_list = NewBoardList},
    {ok, NewData};
do(_) ->
    {false, ?T("公会宝库数据转换失败")}.

%%物品信息数据转换
do_item(Data = #market_item{ver = ?guild_marketplace_market_item_ver }) ->
    Data;
do_item(Data) ->
    ?ERR("公会宝库物品信息数据转换失败"),
    Data.

%%公告信息数据转换
do_board(Data = #market_board{ver = ?guild_marketplace_market_board_ver}) ->
    Data;
do_board(Data) ->
    ?ERR("公会宝库公告信息数据转换失败"),
    Data.
