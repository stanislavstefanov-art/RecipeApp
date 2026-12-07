using FluentAssertions;
using Recipes.Domain.Entities;
using Recipes.Domain.Primitives;

namespace Recipes.Domain.Tests.Entities;

public sealed class ShoppingListClientIdTests
{
    [Fact]
    public void Constructor_WithClientId_UsesIt()
    {
        var id = ShoppingListId.New();

        new ShoppingList("Weekend", null, id).Id.Should().Be(id);
    }

    [Fact]
    public void Constructor_WithoutClientId_GeneratesOne()
    {
        new ShoppingList("Weekend").Id.Value.Should().NotBe(Guid.Empty);
    }

    [Fact]
    public void AddItem_WithClientId_UsesIt()
    {
        var list = new ShoppingList("Weekend");
        var itemId = ShoppingListItemId.New();

        list.AddItem(new Product("Milk"), 2, "l", itemId: itemId);

        list.Items.Single().Id.Should().Be(itemId);
    }

    [Fact]
    public void AddItem_ReplayedWithSameClientId_IsANoOp()
    {
        var list = new ShoppingList("Weekend");
        var product = new Product("Milk");
        var itemId = ShoppingListItemId.New();

        list.AddItem(product, 2, "l", itemId: itemId);
        list.AddItem(product, 2, "l", itemId: itemId);

        list.Items.Should().ContainSingle().Which.Quantity.Should().Be(2);
    }

    [Fact]
    public void AddItem_SameProductWithNewClientId_StillMergesQuantity()
    {
        var list = new ShoppingList("Weekend");
        var product = new Product("Milk");

        list.AddItem(product, 2, "l", itemId: ShoppingListItemId.New());
        list.AddItem(product, 1, "l", itemId: ShoppingListItemId.New());

        list.Items.Should().ContainSingle().Which.Quantity.Should().Be(3);
    }
}
