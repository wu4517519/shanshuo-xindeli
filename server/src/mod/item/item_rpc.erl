%%----------------------------------------------------
%% 物品RPC调用
%% @author shawn
%% @end
%%----------------------------------------------------

-module(item_rpc).
-export([
         handle/3
        ]
       ).

-include("common.hrl").
-include("role.hrl").
-include("package.hrl").
-include("item.hrl").
-include("gain.hrl").
-include("trigger.hrl").
-include("var.hrl").

%% 获取背包物品
handle(10500, {}, #role{p_bag = #package{volume = Volume, open_times = OpenTimes, items = Items}}) ->
    CliItems = item_lib:to_cli_items3(Items),
    {reply, {Volume, OpenTimes, CliItems}};

%% 获取装备背包物品
handle(10501, {}, Role = #role{p_eqm = #package{volume = Volume, open_times = OpenTimes, items = Items}}) ->
    CliItems = item_lib:to_cli_items3(Items),
    {reply, {Volume + month_card:package_vol(Role), OpenTimes, CliItems}};

%% 获取家园背包物品
handle(10502, {}, #role{p_home = #package{volume = Volume, open_times = OpenTimes, items = Items}}) ->
    CliItems = item_lib:to_cli_items3(Items),
    {reply, {Volume, OpenTimes, CliItems}};

%% 获取宠物背包物品
handle(10503, {}, #role{pet_bag = #package{volume = Volume, open_times = OpenTimes, items = Items}}) ->
    CliItems = item_lib:to_cli_items3(Items),
    {reply, {Volume, OpenTimes, CliItems}};

%% 使用物品
handle(10515, {Id, Num, Args}, Role = #role{p_bag = Bag}) when Num > 0 ->
    case package:find(by_id, Id, Bag) of
        false ->
            {reply, {?false, 0, ?T("物品不存在,无法使用")}};
        {ok, #item{quantity = Q}} when Q < Num ->
            {reply, {?false, 0, ?T("物品数量不足, 无法使用")}};
        {ok, Item = #item{base_id = BaseId}} ->
            role:send_buff_begin(),
            case item_use:use(Item, Args, Num, Role) of
                {false, Msg} -> 
                    role:send_buff_clean(),
                    {reply, {?false, BaseId, Msg}};
                {expire, NewRole} -> 
                    role:send_buff_clean(),
                    {reply, {?true, BaseId, <<>>}, NewRole};
                {ok, NRole} ->
                    role:send_buff_flush(),
                    {reply, {?true, BaseId, <<>>}, NRole};
                {ok, Msg, NRole} ->
                    role:send_buff_flush(),
                    {reply, {?true, BaseId, Msg}, NRole}
            end
    end;

%% 删除背包物品
%% handle(10520, {Id, Type}, #role{lev = Lev}) when Lev < 40 ->
%%     {reply, {?false, Id, Type, ?T("等级不足40级，不能删除物品")}};
handle(10520, {Id, ?package_type_bag}, Role = #role{p_bag = Bag}) ->
    case package:find(by_id, Id, Bag) of
        false -> {reply, {?false, Id, ?package_type_bag, ?T("未发现物品")}};
        {ok, #item{base_id = BaseId, quantity = Q}} ->
            case role_gain:do(Role, [#loss{label = item_id, val = [{Id, Q}], flag=default_del_iflag}]) of
                {false, Loss} -> {reply, {?false, Id, ?package_type_bag, Loss#loss.msg}};
                {ok, Role1} ->
                    NRole = role_trigger:fire(#evt_del_item{base_id = BaseId, num = Q}, Role1),
                    {reply, {?true, Id, ?package_type_bag, <<>>}, NRole}
            end
    end;

%% 出售物品
handle(10521, {Storage, SellList = [_ | _]}, Role) ->
    {reply, {item_misc:sell_info(Role, Storage, SellList)}};

%% 出售物品
handle(10522, {Storage, SellList = [_ | _]}, Role) ->
    case item_misc:sell(Role, Storage, SellList) of
        {false, Reason} ->
            {reply, {?false, Reason}};
        {ok, NRole, Msg} ->
            {reply, {?true, Msg}, NRole};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 道具合成处理
handle(10523, {Id, Flag}, Role) ->
    role:send_buff_begin(),
    case item_product:make(Role, Id, Flag) of
        {false, Reason} ->
            role:send_buff_clean(),
            {reply, {?false, Reason}};
        {ok, NRole} ->
            role:send_buff_flush(),
            {reply, {?true, <<>>}, NRole}
    end;

%% 设置自动出售
handle(10524, {L}, Role) ->
    L1 = [N || N <- L, N > 0 andalso N < 6],
    NRole = var:set_var(Role, other, ?var_other_auto_sell_eqm, L1),
    {ok, NRole};

%% 获取自动出售设置
handle(10525, {}, Role) ->
    {reply, {var:get_var(Role, other, ?var_other_auto_sell_eqm, [])}};

%% 装备背包扩容
handle(10526, {Type}, Role) ->
    case package:add_volume(Role, Type) of
        {ok, NewRole} ->
            package:push_package_volume(NewRole, Type),
            notice:alert(NewRole, ?T("扩容成功")),
            {ok, NewRole};
        {false, Msg} ->
            notice:alert(Role, Msg),
            ok
    end;

%% 装备预计产出时间
handle(10528, {}, Role) ->
    dungeon:push_item_speed(Role),
    ok;

%% 分享物品
handle(10535, {Type, Id, PartnerId, Code}, Role) ->
    case item_share:share(Role, Type, Id, PartnerId) of
        {false, Msg} ->
            {reply, {?false, Msg, 0, 0, 0, Code}};
        {ok, ShareId, Bid, Count} ->
            {reply, {?true, <<>>, ShareId, Bid, Count, Code}}
    end;

%% 查看分享
handle(10536, {Sid, ShareId}, _Role) ->
    item_share:look_share(Sid, ShareId),
    ok;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?ERR("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
