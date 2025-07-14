%%----------------------------------------------------
%% 物品使用效果处理
%% @author shawn
%% @end
%%----------------------------------------------------

-module(item_effect).
-export([
        do/5
        ,msg/3
    ]
).

-include("common.hrl").
-include("role.hrl").
-include("item.hrl").
-include("gain.hrl").
-include("assets.hrl").
-include("charge.hrl").

%% @doc 提示
msg(_ItemBase, _Msg, _Role) ->
    ok.

-spec do(list(), #item_base{}, #role{}, Num::integer(), Args::tuple()) -> {ok, #role{}} | {false, bitstring()}.
do(_, _ItemBase, Role, Num, _Args) when Num =< 0 -> {ok, Role};
do([], _ItemBase, Role, _Num, _Args) -> {ok, Role};
do([H | T], ItemBase, Role, Num, Args) ->
    case do(H, ItemBase, Role, Num, Args) of
        {ok, Nr} -> do(T, ItemBase, Nr, Num, Args);
        {false, Reason} -> {false, Reason}
    end;

do({?item_effect_coin, Value}, ItemBase, Role, Num, _Args) ->
    case role_gain:do_notice(Role, [#gain{label = coin, val = Value * Num}]) of
        {ok, NewRole} ->
            {ok, NewRole};
        {false, Msg} ->
            {false, Msg};
        Err ->
            ?DEBUG("[~s]使用[~s]失败:~w", [Role#role.name, ItemBase#item_base.name, Err]),
            Msg = error_msg(Role, ItemBase, Err),
            {false, Msg}
    end;

%% 增加元宝
do({?item_effect_gold, Value}, ItemBase, Role, Num, _Args) ->
    case role_gain:do_notice(Role, [#gain{label = gold, val = Value * Num}]) of
        {ok, NewRole} ->
            {ok, NewRole};
        {false, Msg} ->
            {false, Msg};
        Err ->
            ?DEBUG("[~s]使用[~s]失败:~w", [Role#role.name, ItemBase#item_base.name, Err]),
            Msg = error_msg(Role, ItemBase, Err),
            {false, Msg}
    end;

%% 增加体力
do({?item_effect_energy, Value}, ItemBase, Role, Num, _Args) ->
    case role_gain:do_notice(Role, [#gain{label = energy, val = Value * Num}]) of
        {ok, NewRole} ->
            {ok, NewRole};
        {false, Msg} ->
            {false, Msg};
        Err ->
            ?DEBUG("[~s]使用[~s]失败:~w", [Role#role.name, ItemBase#item_base.name, Err]),
            Msg = error_msg(Role, ItemBase, Err),
            {false, Msg}
    end;

%% 增加伙伴经验池
do({?item_effect_partner_exp_all, Value}, ItemBase, Role, Num, _Args) ->
    case role_gain:do_notice(Role, [#gain{label = partner_exp_all, val = Value * Num}]) of
        {ok, NewRole} ->
            {ok, NewRole};
        {false, Msg} ->
            {false, Msg};
        Err ->
            ?DEBUG("[~s]使用[~s]失败:~w", [Role#role.name, ItemBase#item_base.name, Err]),
            Msg = error_msg(Role, ItemBase, Err),
            {false, Msg}
    end;

%% 添加伙伴
do({?item_effect_add_partner, PartnerBid}, _ItemBase, Role, Num, Args) ->
    Fun = fun(Bid, {ok, TempR}) ->
              case partner:add_partners(TempR, Bid, list_util:keyfind(source, Args, null)) of
                  NewR = #role{} -> {ok, NewR};
                  {false, Msg} ->
                      ?ERR("使用道具加伙伴ERR ~w, ~w, Msg ~w",[Role#role.id, PartnerBid, Msg]),
                      {false, Msg}
              end;
             (_Bid, Other) -> Other
          end,
    case lists:foldl(Fun, {ok, Role}, lists:duplicate(Num, PartnerBid)) of
        {ok, NewRole} -> {ok, NewRole};
        {false, Msg} -> {false, Msg}
    end;

%% 激活伙伴皮肤
do({?item_effect_partner_skin, {BaseId, TimeOut, Award}}, _ItemBase, Role, _Num, _Args) ->
    case partner_skin:add_skin(Role, BaseId, TimeOut, Award) of
        {ok, NewRole} ->
            {ok, NewRole};
        {false, Msg} ->
            {false, Msg}
    end;

%% 位面英雄恢复
do({?item_effect_planes_reply, _}, _ItemBase, Role, _Num, _Args) ->
    case planes:reply(Role) of
        {ok, NewRole} ->
            {ok, NewRole};
        {false, Msg} ->
            {false, Msg}
    end;

%% 发送回归红包
do({?item_effect_return_red_packet, _}, _ItemBase, Role, Num, _Args) ->
    case holiday_return_new_red_packet:send_red_packet(Role, Num) of
        {ok, NewRole} ->
            {ok, NewRole};
        {false, Msg} ->
            {false, Msg}
    end;

%% 家园形象
do({?item_effect_home_id, Id}, ItemBase, Role, _Num, _Args) ->
    case home:item_activate_look(Role, Id) of
        {ok, NewRole} ->
            notice:alert(util:fbin(?T("已激活~ts"), [color:format({red, ItemBase#item_base.name})])),
            {ok, NewRole};
        {false, Msg} ->
            {false, Msg}
    end;

%% 激活荣誉徽章
do({?item_effect_room_honor, BaseId}, _ItemBase, Role, _Num, _Args) ->
    case role_room_honor:add_honor(Role, BaseId) of
        {ok, NewRole} ->
            {ok, NewRole};
        {false, Msg} ->
            {false, Msg}
    end;

%% 增加元宝
do({?item_effect_add_buff, BuffId}, _ItemBase, Role, _Num, _Args) ->
    role_buff:add_buff(Role, BuffId);

%% 充值物品
do({?item_effect_pay, Id}, _ItemBase, Role, Num, _Args) ->
    #charge_data{gold = Gold0, vip_exp = VipExp0} = charge_data:get(Id),
    Gold = Gold0 * Num,
    VipExp = VipExp0 * Num,
    case role_gain:do_notice(Role, [#gain{label=gold_acc, val=Gold}, #gain{label=gold, val=Gold},#gain{label=vip_exp,val=VipExp}]) of
        {ok, Role1} ->
            {ok, charge:fire(Role1, #{gold=>Gold, package_id=>Id,flag=>use_item, currency_type=>rmb, money=>0, sn=><<>>, data_mod=>charge_data})};
        _ ->
            ?ERR("角色Id:~w, 名字:~w, 损益操作失败", [Role#role.id, Role#role.name]),
            {false, ?T("充值失败")}
    end;

%% VIP经验
do({?item_effect_vip_exp, Exp}, _ItemBase, Role, Num, _Args) ->
    case role_gain:do_notice(Role, [#gain{label=vip_exp,val= Exp * Num}]) of
        {ok, Role1} ->
            role_lib:push_base_info(Role1),
            notice:alert(util:format_ex(?T("恭喜获得~sVIP经验值"), [color:format({green, Exp * Num})])),
            {ok, Role1};
        _ ->
            {ok, Role}
    end;

%% 激活头像框并使用
do({?item_effect_avatar, {BaseId, ?true}}, ItemBase, Role, _Num, _Args) ->
    case avatar:add(Role, BaseId) of
        {ok, NewRole} ->
            notice:alert(NewRole, ?T("成功激活头像框")),
            case avatar:use(NewRole, BaseId) of
                {ok, NewRole1} ->
                    {ok, NewRole1};
                _ ->
                    notice:alert(NewRole, ?T("头像框已自动续期")),
                    {ok, NewRole}
            end;
        Err ->
            ?DEBUG("[~ts]使用[~ts]失败:~w", [Role#role.name, ItemBase#item_base.name, Err]),
            Msg = error_msg(Role, ItemBase, Err),
            {false, Msg}
    end;

%% 激活头像框
do({?item_effect_avatar, BaseId}, ItemBase, Role, _Num, _Args) ->
    case avatar:add(Role, BaseId) of
        {ok, NewRole} ->
            notice:alert(NewRole, ?T("成功激活头像框")),
            {ok, NewRole};
        Err ->
            ?DEBUG("[~ts]使用[~ts]失败:~w", [Role#role.name, ItemBase#item_base.name, Err]),
            Msg = error_msg(Role, ItemBase, Err),
            {false, Msg}
    end;

%% 激活聊天框
do({?item_effect_say_frame, BaseId}, ItemBase, Role, _Num, _Args) ->
    case say_frame:add(Role, BaseId) of
        {ok, NewRole} ->
            notice:alert(NewRole, ?T("成功激活聊天框")),
            {ok, NewRole};
        Err ->
            ?DEBUG("[~ts]使用[~ts]失败:~w", [Role#role.name, ItemBase#item_base.name, Err]),
            Msg = error_msg(Role, ItemBase, Err),
            {false, Msg}
    end;

%% 激活称号
do({?item_effect_honor, BaseId}, ItemBase, Role, _Num, _Args) ->
    case honor:add(Role, BaseId) of
        {ok, NewRole} ->
            notice:alert(NewRole, ?T("成功激活称号")),
            {ok, NewRole};
        Err ->
            ?DEBUG("[~ts]使用[~ts]失败:~w", [Role#role.name, ItemBase#item_base.name, Err]),
            Msg = error_msg(Role, ItemBase, Err),
            {false, Msg}
    end;

%% 迁城令
do({?item_effect_w_move, Val}, _ItemBase, Role, Num, _Args) ->
    case role_gain:do_notice(Role, [#gain{label=w_move,val= Val * Num}]) of
        {ok, Role1} ->
            {ok, Role1};
        _ ->
            {ok, Role}
    end;

%% 获得神格
do({?item_effect_hero_soul, Value}, ItemBase, Role, Num, _Args) ->
    case role_gain:do_notice(Role, [#gain{label = hero_soul, val = Value * Num}]) of
        {ok, NewRole} ->
            {ok, NewRole};
        {false, Msg} ->
            {false, Msg};
        Err ->
            ?DEBUG("[~s]使用[~s]失败:~w", [Role#role.name, ItemBase#item_base.name, Err]),
            Msg = error_msg(Role, ItemBase, Err),
            {false, Msg}
    end;

%% 联盟成员红包
do({?item_effect_guild_mem_red_packet, Data}, _ItemBase, Role, 1, _Args) ->
    guild_mem_red_packet:item_send(Role, Data);

%% 添加指定等级伙伴
do({?item_effect_add_lev_partner, {PartnerBid, InitStar, InitLev}}, _ItemBase, Role, Num, Args) ->
    Fun = fun(Bid, {ok, TempR}) ->
        case partner:add_partners(TempR, Bid, list_util:keyfind(source, Args, null), InitLev, InitStar) of
            NewR = #role{} -> {ok, NewR};
            {false, Msg} ->
                ?ERR("使用道具加伙伴ERR ~w, ~w级, ~w, Msg ~w",[Role#role.id, InitLev, PartnerBid, Msg]),
                {false, Msg}
        end;
        (_Bid, Other) -> Other
          end,
    case lists:foldl(Fun, {ok, Role}, lists:duplicate(Num, PartnerBid)) of
        {ok, NewRole} -> {ok, NewRole};
        {false, Msg} -> {false, Msg}
    end;

%% 激活圣器
%% do({?item_effect_activate_hallows, BaseId}, ItemBase, Role, _Num, _Args) ->
%%     case hallows:activate(Role, BaseId) of
%%         {ok, NewRole} ->
%%             notice:alert(NewRole, ?T("成功激活圣器")),
%%             {ok, NewRole};
%%         Err ->
%%             ?DEBUG("[~ts]使用[~ts]失败:~w", [Role#role.name, ItemBase#item_base.name, Err]),
%%             Msg = error_msg(Role, ItemBase, Err),
%%             {false, Msg}
%%     end;

%% 获取指定星级的神器
do({?item_effect_partner_artifact, {ArtifactId, Star}}, ItemBase, Role, Num, _Args) ->
    case partner_artifact:add_star_artifact(Role, Star, {ArtifactId, Num}) of
        {ok, NewRole} ->
            notice:alert(NewRole, ?T("获取神器成功")),
            {ok, NewRole};
        {false, Msg1} ->
            Msg2 = util:fbin(?T("使用~ts失败,"), [color:format({item, ItemBase})]),
            Msg = <<Msg2/binary, Msg1/binary>>,
            {false, Msg}
    end;

%% 激活指定特权
do({?item_effect_activate_privilege, Id}, ItemBase, Role, _Num, _Args) ->
    case privilege:activate(Role, Id) of
        {ok, NewRole} ->
            {ok, NewRole};
        {false, Msg1} ->
            ?DEBUG("[~ts]使用[~ts]失败", [Role#role.name, ItemBase#item_base.name]),
            Msg2 = util:fbin(?T("使用~ts失败,"), [color:format({item, ItemBase})]),
            Msg = <<Msg2/binary, Msg1/binary>>,
            {false, Msg}
    end;

%% 增加额外头像
do({?item_effect_activate_face, Id}, _ItemBase, Role, _Num, _Args) ->
    NewRole = role_face:add_face(Role, Id),
    {ok, NewRole};

%% 激活周卡
do({?item_effect_activate_week_card, Id}, _ItemBase, Role, _Num, _Args) ->
    NewRole = week_card:activate(Role, Id),
    {ok, NewRole};

%% 激活明信片
do({?item_effect_home_pet_add_photos, Id}, _ItemBase, Role, _Num, _Args) ->
    NewRole = home_pet_lib:add_photos(Role, Id),
    {ok, NewRole};
%% 激活日记
do({?item_effect_home_pet_add_diarys, Id}, _ItemBase, Role, _Num, _Args) ->
    NewRole = home_pet_lib:add_diarys(Role, Id),
    {ok, NewRole};

%% 容错
do(Eff, ItemBase, Role, _Num, _Args) ->
    ?ERR("[~s]错误的物品[item_base:~w]使用效果:~w", [Role#role.name, ItemBase, Eff]),
    {false, ?T("使用物品失败")}.

%% @doc 处理使用物品失败返回信息
error_msg(_Role, ItemBase = #item_base{}, _Err) ->
    util:fbin(?T("使用~ts失败"), [color:format({item, ItemBase})]).
