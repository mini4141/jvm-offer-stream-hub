package hub.offer.actors;

import akka.actor.typed.ActorRef;
import akka.actor.typed.Behavior;
import akka.actor.typed.javadsl.Behaviors;
import hub.offer.model.OfferView;
import java.util.HashMap;
import java.util.Map;
import java.util.Optional;
import java.util.function.Consumer;
import java.util.function.LongConsumer;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

/** Guardian plus one child actor per hot offer. Single node, no cluster. */
public final class OfferActors {
    private static final Logger log = LoggerFactory.getLogger(OfferActors.class);

    private OfferActors() {}

    public sealed interface Command {}
    public record Update(OfferView offer) implements Command {}
    public record Lookup(long id, ActorRef<Optional<OfferView>> replyTo) implements Command {}
    public record Evict(long id, ActorRef<Boolean> replyTo) implements Command {}

    sealed interface Child {}
    record Set(OfferView offer) implements Child {}
    record Get(ActorRef<Optional<OfferView>> replyTo) implements Child {}
    record Stop() implements Child {}

    public static Behavior<Command> guardian(Consumer<OfferView> cacheWrite, LongConsumer cacheEvict) {
        return Behaviors.setup(ctx -> {
            Map<Long, ActorRef<Child>> children = new HashMap<>();
            return Behaviors.receiveMessage(msg -> {
                switch (msg) {
                    case Update u -> {
                        ActorRef<Child> ref = children.computeIfAbsent(u.offer().id(),
                                id -> ctx.spawn(offer(u.offer(), cacheWrite), "offer-" + id));
                        ref.tell(new Set(u.offer()));
                    }
                    case Lookup l -> {
                        ActorRef<Child> ref = children.get(l.id());
                        if (ref == null) {
                            l.replyTo().tell(Optional.empty());
                        } else {
                            ref.tell(new Get(l.replyTo()));
                        }
                    }
                    case Evict e -> {
                        ActorRef<Child> ref = children.remove(e.id());
                        if (ref != null) {
                            ref.tell(new Stop());
                            cacheEvict.accept(e.id());
                            log.info("actor-eviction offer={} actor stopped and redis key removed", e.id());
                        }
                        e.replyTo().tell(ref != null);
                    }
                }
                return Behaviors.same();
            });
        });
    }

    private static Behavior<Child> offer(OfferView state, Consumer<OfferView> cacheWrite) {
        return Behaviors.receiveMessage(msg -> switch (msg) {
            case Set s -> {
                cacheWrite.accept(s.offer());
                yield offer(s.offer(), cacheWrite);
            }
            case Get g -> {
                g.replyTo().tell(Optional.of(state));
                yield Behaviors.same();
            }
            case Stop x -> Behaviors.stopped();
        });
    }
}
