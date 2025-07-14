%%----------------------------------------------------
%% 物品使用相关处理
%% @author shawn
%% @end
%%----------------------------------------------------

-module(item_use).
-export([
        use/4
        ,use_not_loss/3
        ,rpc_use/3
    ]
).

-include("common.hrl").
-include("role.hrl").
-include("condition.hrl").
-include("item.hrl").
-include("gain.hrl").
-include("package.hrl").
-include("trigger.hrl").
-include("log.hrl").
-include("vip.hrl").

%% @doc 使用物品
-spec use(#item{}, Args, pos_integer(), #role{}) -> {false, bitstring()} | {ok, #role{}} | {ok, bitstring(), #role{}}
    when Args :: [{non_neg_integer(), non_neg_integer(), bitstring()}].
use(Item, Args, Num, Role) ->
    case check_time(Item, Role) of
        {expire, NewRole} -> {expire, NewRole};
        {false, Reason} -> {false, Reason};
        true ->
            case check_item(Item, Role) of
                {false, Reason} -> {false, Reason};
                {true, BaseItem} ->
                    case check_cond(BaseItem, Role) of
                        true ->
                            case item_to_rule(Item) of
                                false -> {false, ?T("该物品不能使用")};
                                Rule ->
                                    case max_to_use(Role, BaseItem, Args, Num) of
                                        {ok, MaxNum} ->
                                            case role_gain:do(Role, [#loss{label = item_id, val = [{Item#item.id, MaxNum}], flag = del_use_item}]) of
                                                {ok, NewRole} ->
                                                    log:loss_item([{Item#item.base_id, MaxNum}], NewRole, ?log_use_item, util:fbin("args:~w", [Args])),
                                                    do_use_item(Rule, Item, BaseItem, Args, MaxNum, NewRole);
                                                _ ->
                                                    {false, ?T("道具数量不足")}
                                            end;
                                        {false, Reason} ->
                                            {false, Reason}
                                    end
                            end;
                        {false, Reason} ->
                            {false, Reason}
                    end
            end
    end.

check_cond(#item_base{condition = Cond}, Role) ->
    do_check_cond(Cond, Role).

do_check_cond([], _Role) ->
    true;
do_check_cond([{vip, Min, Max} | Rest], Role = #role{m_vip = #m_vip{lev = VipLev}}) ->
    case VipLev >= Min andalso VipLev =< Max of
        true ->
            do_check_cond(Rest, Role);
        _ ->
            {false, ?T("vip等级不符合使用要求")}
    end.

%% @doc 直接指定道具使用
-spec use_not_loss(#role{}, #item{}, list()) -> {ok, #role{}} | {ok, bitstring(), #role{}} | {false, bitstring()}.
use_not_loss(Role, Item = #item{quantity = Num}, Args) ->
    case check_item(Item, Role) of
        {false, Reason} -> {false, Reason};
        {true, BaseItem} ->
            case item_to_rule(Item) of
                false -> {false, ?T("该物品不能使用")};
                Rule ->
                    case max_to_use(Role, BaseItem, Args, Num) of
                        {ok, MaxNum} when MaxNum < Num ->
                            {false, util:fbin(?T("道具[~ts]超出使用限制"), [BaseItem#item_base.name])};
                        {ok, MaxNum} ->
                            do_use_item(Rule, Item, BaseItem, Args, MaxNum, Role);
                        {false, Reason} ->
                            {false, Reason}
                    end
            end
    end.

%% @doc RPC调用使用物品
-spec rpc_use(#role{}, #item{} | [#item{}], IsAutoUse::0..1) -> ok.
rpc_use(Role, #item{id = Id, quantity = Num}, ?true) ->
    role:redirect(Role#role.pid, 10515, {Id, Num, []});
rpc_use(Role, [Item | T], IsAutoUse = ?true) ->
    rpc_use(Role, Item, IsAutoUse),
    rpc_use(Role, T, IsAutoUse);
rpc_use(_Role, _, _IsAutoUse) -> ok.

%% @doc 过期道具检测
check_time(Item = #item{id = Id, quantity = Num}, Role) ->
    case item:check_expire(Item) of
        true -> %% 过期
            case role_gain:do(Role, [#loss{label = item_id, val = [{Id, Num}]}]) of
                {ok, NewRole} ->
                    {expire, NewRole};
                {false, _L} ->
                    {false, ?T("道具过期，使用失败")}
            end;
        false ->
            case item:check_start(Item) of
                true -> true;
                false -> {false, ?T("未到开启时间, 无法提前使用")}
            end
    end.

%% @doc 对物品使用进行预检测
check_item(#item{base_id = BaseId}, _Role) ->
    case item_data:get(BaseId) of
        false  -> {false, ?T("不存在该物品")};
        BaseItem = #item_base{} -> {true, BaseItem}
%%            {NewConds, _, _, _} = item:make_cond(Lev, Career, Sex, Conds),   %% 屏蔽等级检查
%%            case role_cond:check(NewConds, Role) of
%%                {false, Cond} -> {false, Cond#condition.msg};
%%                true -> {true, BaseItem}
%%            end
    end.

%% @doc 根据规则转换成使用规则
%% 物品使用
item_to_rule(Item = #item{base_id = BaseId}) ->
    do_item_to_rule(Item, item_data:get(BaseId)).
do_item_to_rule(_Item, #item_base{use_type = ?item_use_not}) -> false;
%%-------------------------------------------------
%% 衣橱的必须在穿戴的前面
do_item_to_rule(_Item, #item_base{use_type = ?item_use_puton}) -> puton;
%%-------------------------------------------------
%% 其他类型道具
%%-----------------------------------------------
do_item_to_rule(_Item, #item_base{type = ?item_type_gift}) -> gift;
do_item_to_rule(_Item, #item_base{type = ?item_type_gift_chose}) -> gift_chose;
do_item_to_rule(_Item, #item_base{type = ?item_type_exchange_expire_gift}) -> exchange_expire_gift;
do_item_to_rule(_, _) -> normal.

%% @doc 按照不同规则使用物品
%% do_use_item(Flag, Item, Num, Role) -> {false, Reason} | {ErrCode, Msg} |{ok, Msg, NewRole} | {ok, NewRole}

%% 使用礼包道具
do_use_item(gift, #item{base_id = Bid, bind = Bind}, _BaseItem, _Args, Num, Role) ->
    gift:open(Role, Bid, Bind, Num);

%% 使用礼包道具
do_use_item(gift_chose, #item{base_id = Bid, bind = Bind}, #item_base{ext = [N]}, Args, Num, Role) when (length(Args) - 1) =< N andalso length(Args) > 1 ->
    ChooseIdList = [I || {Name,I,_} <- Args, Name =:= 1],
    case lists:keyfind(2, 1, Args) of
        {_, SortId, _} ->
            GiftList = gift_data:sort_id_list({Bid, SortId}),
            case in_list(ChooseIdList, GiftList) of
                true ->
                    gift:chose(Role, Bid, Bind, Num, ChooseIdList, SortId);

                _ ->
                    ?DEBUG("open_gift_chose======~w,id:~w", [Args, ChooseIdList]),
                    {false, ?T("开启礼包失败")}
            end;
        _ ->
            ?DEBUG("open_gift_chose======~w,id:~w", [Args, ChooseIdList]),
            {false, ?T("开启礼包失败")}
    end;
do_use_item(gift_chose, _, _BaseItem, _Args, _Num, _Role) ->
    ?DEBUG("open_gift_chose======~w", [_Args]),
    {false, ?T("开启礼包失败")};

%% 使用商城时效礼包道具
do_use_item(exchange_expire_gift, Item, BaseItem, _Args, Num, Role) ->
    gift:exchange_expire(Role, Item, BaseItem, Num);

%% 使用普通型物品，仅限effect效果处理的物品
do_use_item(normal, Item = #item{base_id = ItemBid}, BaseItem, Args, Num, Role) ->
    case item:use_normal(Role, Item, BaseItem, Num, Args) of
        {ok, UseRole} ->
            log:log_assets(all, Role, UseRole, ?log_use_item, util:fbin("使用物品:~w*~w", [ItemBid, Num])),
            {ok, UseRole};
        {false, Reason} ->
            {false, Reason}
    end;

do_use_item(_, _Item, _BaseItem, _Args, _Num, _Role) ->
    ?ERR("使用道具匹配错误:~w", [_BaseItem]),
    {false, ?T("道具不能直接使用")}.

%% -----------------------------
%% 内部物品使用
%% -----------------------------

%% 所选id是否在本组id内
in_list([], _GiftList) ->
    true;
in_list([Id | Rest], GiftList) ->
    case lists:member(Id, GiftList) of
        true ->
            in_list(Rest, GiftList);
        _ ->
            false
    end.

max_to_use(_Role, _ItemBase, _Args, Num) ->
    {ok, Num}.
