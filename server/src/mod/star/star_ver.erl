%%----------------------------------------------------
%% 星命数据转换
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(star_ver).
-export([
    do/1
]).
-include("common.hrl").
-include("role.hrl").
-include("star.hrl").
-include("item.hrl").

do(MStar = #m_star{star_list = List}) ->
    NList2 = [do_star_ver(StarT) || StarT <- List],
    {ok, MStar#m_star{star_list = NList2}};
do(MStar) ->
    ?ERR("未知的旧数据:~w", [MStar]),
    {ok, MStar}.

do_star_ver({star, Ver =  1, SetId, BreakLev, Lev, Natals, AddAttr, FetterAttr, SetSkillId}) ->
    %% 把存放在enchant的升星数据转移
    NNatals = [item_ver:do(I, #{source => star}) || I <- Natals],
    NewNatals = [I#item{enchant = Lev, star_lev = Enchant, break_count = BreakLev}|| I = #item{enchant = Enchant}<- NNatals],
    do_star_ver({star, Ver + 1, SetId, BreakLev, Lev, NewNatals, AddAttr, FetterAttr, SetSkillId, 0});
do_star_ver(Star = #star{ver = Ver =  2}) ->
    do_star_ver(Star#star{ver = Ver + 1});
do_star_ver({star, Ver =  2, SetId, BreakLev, Lev, Natals, AddAttr, FetterAttr, SetSkillId}) ->
    do_star_ver({star, Ver + 1, SetId, BreakLev, Lev, Natals, AddAttr, FetterAttr, SetSkillId, 0});
do_star_ver(Star = #star{ver = ?STAR_VER, natals = Natals}) ->
    NNatals = [item_ver:do(I, #{source => star}) || I <- Natals],
    NewNatals = [I#item{enchant = max(Lev, 1)}|| I = #item{enchant = Lev}<- NNatals],
    NStar = Star#star{natals = NewNatals},
    star_lib:cal_star(NStar);
do_star_ver(Star) ->
    ?ERR("错误的星命数据:~w", [Star]),
    Star.